-- =====================================================================
-- FILE   : 01_setup_and_baseline.sql
-- PHASE  : 0 - Setup and SQL Baseline (10 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- 0.1  Create ENROLLMENT_AUDIT table + sequence (idempotent).
-- 0.2  Three baseline SQL queries that measure how clean the data is
--      BEFORE any trigger exists.  The same queries are run again in
--      Phase 5 to show the project cleaned the data.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK ON
SET VERIFY OFF

PROMPT ==========================================================
PROMPT  PHASE 0.1 : ENROLLMENT_AUDIT table + sequence
PROMPT ==========================================================

DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_cnt
    FROM   user_tables
    WHERE  table_name = 'ENROLLMENT_AUDIT';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id       NUMBER        PRIMARY KEY,
                enrollment_id  NUMBER,
                student_id     NUMBER,
                course_id      NUMBER,
                action         CHAR(1)       NOT NULL
                               CHECK (action IN (''I'',''U'',''D'')),
                old_status     VARCHAR2(20),
                new_status     VARCHAR2(20),
                old_score      NUMBER(5,2),
                new_score      NUMBER(5,2),
                old_grade      VARCHAR2(2),
                new_grade      VARCHAR2(2),
                changed_by     VARCHAR2(30)  DEFAULT USER,
                changed_at     TIMESTAMP     DEFAULT SYSTIMESTAMP
            )';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept.');
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM   user_sequences
    WHERE  sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept.');
    END IF;
END;
/

PROMPT ==========================================================
PROMPT  PHASE 0.2 (a) : Grade mismatches
PROMPT  (stored grade differs from what R5 would assign to the score)
PROMPT ==========================================================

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
           WHEN e.score IS NULL        THEN NULL
           WHEN e.score >= 90          THEN 'A'
           WHEN e.score >= 80          THEN 'B'
           WHEN e.score >= 70          THEN 'C'
           WHEN e.score >= 60          THEN 'D'
           ELSE                              'F'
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

PROMPT ==========================================================
PROMPT  PHASE 0.2 (b) : Capacity check
PROMPT  (courses whose Active enrollment count exceeds max_students)
PROMPT  An empty result is a valid answer.
PROMPT ==========================================================

COLUMN course_id   FORMAT 9999
COLUMN course_code FORMAT A10
COLUMN active_cnt  FORMAT 9999
COLUMN max_seats   FORMAT 9999

SELECT c.course_id,
       c.course_code,
       COUNT(e.enrollment_id) AS active_cnt,
       c.max_students         AS max_seats
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER  BY c.course_id;

PROMPT ==========================================================
PROMPT  PHASE 0.2 (c) : Formatting check
PROMPT  (students whose email is not lowercase, or whose first/last
PROMPT   name is not in proper case)
PROMPT ==========================================================

COLUMN student_id FORMAT 9999
COLUMN first_name FORMAT A20
COLUMN last_name  FORMAT A20
COLUMN email      FORMAT A35

SELECT student_id,
       first_name,
       last_name,
       email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;

PROMPT ==========================================================
PROMPT  Phase 0 complete.  Note down the ROW COUNT of each query
PROMPT  for the README (they are the "BEFORE" numbers).
PROMPT ==========================================================
