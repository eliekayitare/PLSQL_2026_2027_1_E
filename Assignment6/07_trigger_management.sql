-- =====================================================================
-- FILE   : 07_trigger_management.sql
-- PHASE  : 5.2 - Trigger Management (5 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- DBA-style script: inventory of all triggers, demonstrate DISABLE /
-- ENABLE of trg_enrollments_audit, confirm every trigger + package is
-- VALID / ENABLED, and re-run the three Phase 0 baseline queries.
--
-- NOTE : ALTER TRIGGER is DDL.  It issues an implicit COMMIT, so this
--        script is kept OUTSIDE 06_go_live_test.sql (see README Q2).
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET VERIFY OFF

PROMPT ==========================================================
PROMPT  1. All triggers in the schema (USER_TRIGGERS)
PROMPT ==========================================================
COLUMN trigger_name     FORMAT A32
COLUMN table_name       FORMAT A14
COLUMN trigger_type     FORMAT A22
COLUMN triggering_event FORMAT A30
COLUMN status           FORMAT A10

SELECT trigger_name, table_name, trigger_type,
       triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

PROMPT ==========================================================
PROMPT  2. Disable trg_enrollments_audit, run an UPDATE, confirm
PROMPT     no audit row written, rollback, re-enable the trigger.
PROMPT ==========================================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

-- Confirm the status changed
SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

DECLARE
    v_before NUMBER;
    v_after  NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_before
    FROM   enrollment_audit
    WHERE  enrollment_id = 1;

    UPDATE enrollments SET score = score WHERE enrollment_id = 1;
    DBMS_OUTPUT.PUT_LINE('UPDATE affected ' || SQL%ROWCOUNT || ' row(s)');

    SELECT COUNT(*) INTO v_after
    FROM   enrollment_audit
    WHERE  enrollment_id = 1;

    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT rows for enrollment 1 before UPDATE: '
                         || v_before);
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT rows for enrollment 1 after  UPDATE: '
                         || v_after);
    IF v_after = v_before THEN
        DBMS_OUTPUT.PUT_LINE('-> No audit row written : PASS (trigger is DISABLED)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('-> Audit row WAS written : FAIL');
    END IF;
END;
/

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT ==========================================================
PROMPT  3. Every trigger VALID + ENABLED, every package VALID
PROMPT ==========================================================

PROMPT -- Triggers:
SELECT trigger_name, status
FROM   user_triggers
ORDER  BY trigger_name;

PROMPT -- Packages (spec + body):
COLUMN object_name FORMAT A22
COLUMN object_type FORMAT A14
COLUMN status      FORMAT A10
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE','PACKAGE BODY')
AND    object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG',
                       'REGISTRAR_PKG','REPORT_PKG','TRG_SUPPORT_PKG')
ORDER  BY object_name, object_type;

PROMPT ==========================================================
PROMPT  4. Re-run the three Phase 0 baseline queries
PROMPT ==========================================================

PROMPT -- 4.a  Grade mismatches --
COLUMN enrollment_id FORMAT 9999
COLUMN student_name  FORMAT A28
COLUMN course_code   FORMAT A10
COLUMN score         FORMAT 999.99
COLUMN stored_grade  FORMAT A6
COLUMN correct_grade FORMAT A7

SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name       AS student_name,
       c.course_code,
       e.score,
       e.grade                                  AS stored_grade,
       CASE
           WHEN e.score IS NULL THEN NULL
           WHEN e.score >= 90   THEN 'A'
           WHEN e.score >= 80   THEN 'B'
           WHEN e.score >= 70   THEN 'C'
           WHEN e.score >= 60   THEN 'D'
           ELSE                      'F'
       END                                      AS correct_grade
FROM   enrollments e
JOIN   students    s ON s.student_id = e.student_id
JOIN   courses     c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade,'#') <>
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE                    'F'
       END
ORDER  BY e.enrollment_id;

PROMPT -- 4.b  Capacity check --
COLUMN course_id   FORMAT 9999
COLUMN active_cnt  FORMAT 9999
COLUMN max_seats   FORMAT 9999

SELECT c.course_id, c.course_code,
       COUNT(e.enrollment_id) AS active_cnt,
       c.max_students         AS max_seats
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER  BY c.course_id;

PROMPT -- 4.c  Formatting check --
COLUMN student_id FORMAT 9999
COLUMN first_name FORMAT A20
COLUMN last_name  FORMAT A20
COLUMN email      FORMAT A35

SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;

PROMPT ==========================================================
PROMPT  Trigger management complete.
PROMPT  (The baseline queries still show the ORIGINAL dirty data
PROMPT   because the Go-Live test ROLLBACK undid G1's grade fix.
PROMPT   Any NEW change from now on will be cleaned on the fly by
PROMPT   trg_enrollments_score and trg_students_validate.)
PROMPT ==========================================================
