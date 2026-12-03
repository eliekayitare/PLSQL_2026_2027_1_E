-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- PURPOSE : Phase 0 - Audit Table Setup and SQL Baseline
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON
SET PAGESIZE 100
SET LINESIZE 180

-- ----------------------------------------------------------------------------
-- 0.1 The Audit Table and Sequence (Rule R7)
-- Creates ENROLLMENT_AUDIT and ENROLLMENT_AUDIT_SEQ if they do not yet exist.
-- ----------------------------------------------------------------------------
DECLARE
    v_table_cnt NUMBER;
    v_seq_cnt   NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO   v_table_cnt
    FROM   user_tables
    WHERE  table_name = 'ENROLLMENT_AUDIT';

    IF v_table_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id       NUMBER,
                enrollment_id  NUMBER,
                student_id     NUMBER,
                course_id      NUMBER,
                action         CHAR(1)       NOT NULL,
                old_status     VARCHAR2(20),
                new_status     VARCHAR2(20),
                old_score      NUMBER(5,2),
                new_score      NUMBER(5,2),
                old_grade      VARCHAR2(2),
                new_grade      VARCHAR2(2),
                changed_by     VARCHAR2(30)  DEFAULT USER,
                changed_at     TIMESTAMP     DEFAULT SYSTIMESTAMP,
                CONSTRAINT pk_enrollment_audit PRIMARY KEY (audit_id),
                CONSTRAINT chk_enr_audit_action CHECK (action IN (''I'', ''U'', ''D''))
            )';
        DBMS_OUTPUT.PUT_LINE('Created table ENROLLMENT_AUDIT.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table ENROLLMENT_AUDIT already exists; keeping existing table.');
    END IF;

    SELECT COUNT(*)
    INTO   v_seq_cnt
    FROM   user_sequences
    WHERE  sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_seq_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE enrollment_audit_seq
                START WITH 1
                INCREMENT BY 1
                NOCACHE';
        DBMS_OUTPUT.PUT_LINE('Created sequence ENROLLMENT_AUDIT_SEQ.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence ENROLLMENT_AUDIT_SEQ already exists; keeping existing sequence.');
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 0.2 SQL Baseline Queries (run before any triggers exist)
-- ----------------------------------------------------------------------------

-- 1. Grade mismatches:
-- Every graded enrollment whose stored grade is not the grade that rule R5
-- gives for its score.
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN ROUND(e.score / 0.5) * 0.5 >= 90 THEN 'A'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 80 THEN 'B'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 70 THEN 'C'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 60 THEN 'D'
           ELSE 'F'
       END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '?') <> CASE
           WHEN ROUND(e.score / 0.5) * 0.5 >= 90 THEN 'A'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 80 THEN 'B'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 70 THEN 'C'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 60 THEN 'D'
           ELSE 'F'
       END
ORDER BY e.enrollment_id;

-- 2. Capacity check:
-- Every course whose number of Active enrollments is greater than max_students.
SELECT c.course_id,
       c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status    = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- 3. Formatting check:
-- Every student whose e-mail is not in lower case or whose first or last name
-- is not in proper case (compare with LOWER and INITCAP).
SELECT student_id,
       first_name,
       last_name,
       email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name))
ORDER BY student_id;
