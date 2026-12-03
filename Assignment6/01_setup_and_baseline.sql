SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Phase   : 0 - Setup and SQL Baseline 
-- Schema  : lecturer (XEPDB1)
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================

-- 0.1 Create ENROLLMENT_AUDIT table and ENROLLMENT_AUDIT_SEQ sequence
DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_cnt
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE enrollment_audit (
                audit_id       NUMBER PRIMARY KEY,
                enrollment_id  NUMBER,
                student_id     NUMBER,
                course_id      NUMBER,
                action         CHAR(1) NOT NULL,
                old_status     VARCHAR2(20),
                new_status     VARCHAR2(20),
                old_score      NUMBER(5,2),
                new_score      NUMBER(5,2),
                old_grade      VARCHAR2(2),
                new_grade      VARCHAR2(2),
                changed_by     VARCHAR2(30) DEFAULT USER NOT NULL,
                changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT chk_enroll_audit_action CHECK (action IN ('I', 'U', 'D'))
            )
        ]';
        DBMS_OUTPUT.PUT_LINE('Created table ENROLLMENT_AUDIT.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table ENROLLMENT_AUDIT already exists.');
    END IF;
END;
/

DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_cnt
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('Created sequence ENROLLMENT_AUDIT_SEQ.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence ENROLLMENT_AUDIT_SEQ already exists.');
    END IF;
END;
/

-- 0.2 Baseline Query 1: Grade mismatches against Rule R5
PROMPT === BASELINE 1: GRADE MISMATCHES ===
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score IS NULL THEN NULL
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '##') <> NVL(
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END,
      '##'
  )
ORDER BY e.enrollment_id;

-- 0.2 Baseline Query 2: Capacity check (Active enrollments > max_students)
PROMPT === BASELINE 2: CAPACITY OVERFLOWS ===
SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;

-- 0.2 Baseline Query 3: Student name and email formatting check
PROMPT === BASELINE 3: STUDENT FORMATTING ISSUES ===
SELECT
    student_id,
    first_name,
    INITCAP(TRIM(first_name)) AS expected_first_name,
    last_name,
    INITCAP(TRIM(last_name)) AS expected_last_name,
    email,
    LOWER(TRIM(email)) AS expected_email,
    status
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name  <> INITCAP(TRIM(last_name))
   OR NVL(email, '') <> LOWER(TRIM(NVL(email, '')))
ORDER BY student_id;