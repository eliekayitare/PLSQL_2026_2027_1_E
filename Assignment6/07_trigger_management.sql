-- ===========================================
-- SCRIPT  : 07_trigger_management.sql
-- Phase   : 5.2 - Trigger management (for the DBA)
-- Purpose : list the triggers, disable and re-enable the audit
--           trigger, check that everything is VALID and ENABLED,
--           run the Phase 0 baseline queries again
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name     FORMAT A30
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A28
COLUMN status           FORMAT A9
COLUMN object_name      FORMAT A30
COLUMN object_type      FORMAT A14
COLUMN valid_status     FORMAT A12
COLUMN enabled_status   FORMAT A14
COLUMN student_name     FORMAT A22
COLUMN course_code      FORMAT A10
COLUMN stored_grade     FORMAT A12
COLUMN correct_grade    FORMAT A13
COLUMN first_name       FORMAT A15
COLUMN last_name        FORMAT A15
COLUMN email            FORMAT A35

VARIABLE g_audit_before NUMBER

PROMPT ===== 1. All triggers with their table, type, event and status =====

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
                        'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
ORDER BY table_name, trigger_name;

PROMPT ===== 2. Disable trg_enrollments_audit and prove no audit row is written =====

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

BEGIN
    SELECT COUNT(*) INTO :g_audit_before FROM enrollment_audit;
END;
/

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT :g_audit_before AS audit_rows_before,
       COUNT(*)        AS audit_rows_after,
       COUNT(*) - :g_audit_before AS new_audit_rows
FROM   enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT ===== 3. Every trigger and package is VALID and ENABLED =====

SELECT t.trigger_name AS object_name,
       'TRIGGER'      AS object_type,
       o.status       AS valid_status,
       t.status       AS enabled_status
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
                        'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
UNION ALL
SELECT object_name, object_type, status, NULL
FROM   user_objects
WHERE  object_name IN ('TRG_SUPPORT_PKG', 'REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REPORT_PKG')
AND    object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY 2, 1;

PROMPT ===== 4a. Baseline again: grade mismatches =====

SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '-') <> CASE
                                WHEN e.score >= 90 THEN 'A'
                                WHEN e.score >= 80 THEN 'B'
                                WHEN e.score >= 70 THEN 'C'
                                WHEN e.score >= 60 THEN 'D'
                                ELSE 'F'
                            END
ORDER BY e.enrollment_id;

PROMPT ===== 4b. Baseline again: capacity check =====

SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_code;

PROMPT ===== 4c. Baseline again: formatting check =====

SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name))
ORDER BY student_id;