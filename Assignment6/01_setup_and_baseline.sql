-- ============================================================================
-- File: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline (INSY 8311 - Assignment 6)
-- Schema: Lecturer schema in XEPDB1 (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS)
-- Author: ONDO ABESSOLO Diamant Anthony | ID: 26237
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 0.1 ENROLLMENT_AUDIT Table and ENROLLMENT_AUDIT_SEQ Sequence
-- ----------------------------------------------------------------------------
DECLARE
    v_table_cnt NUMBER := 0;
    v_seq_cnt   NUMBER := 0;
BEGIN
    SELECT COUNT(*)
      INTO v_table_cnt
      FROM user_tables
     WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_table_cnt = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER        CONSTRAINT pk_enrollment_audit PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1)       CONSTRAINT nn_enr_audit_action NOT NULL,
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER(5,2),
                new_score     NUMBER(5,2),
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30)  DEFAULT USER NOT NULL,
                changed_at    TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT chk_enr_audit_action CHECK (action IN ('I', 'U', 'D'))
            )
        ]';
        DBMS_OUTPUT.PUT_LINE('Created ENROLLMENT_AUDIT table.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists; keeping existing table.');
    END IF;

    SELECT COUNT(*)
      INTO v_seq_cnt
      FROM user_sequences
     WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_seq_cnt = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE SEQUENCE enrollment_audit_seq
                START WITH 1
                INCREMENT BY 1
                NOCACHE
                NOCYCLE
        ]';
        DBMS_OUTPUT.PUT_LINE('Created ENROLLMENT_AUDIT_SEQ sequence.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists; keeping existing sequence.');
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 0.2 SQL Baseline Queries (Before Triggers Exist)
-- ----------------------------------------------------------------------------

--baseline 1: Grade Mismatches (Rule R5 score-to-grade mapping vs stored grade)
SELECT
    e.enrollment_id,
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
    END AS expected_grade
FROM
    enrollments e
JOIN
    students s ON e.student_id = s.student_id
JOIN
    courses c ON e.course_id = c.course_id
WHERE
    e.score IS NOT NULL
    AND NVL(e.grade, '~') <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY
    e.enrollment_id;

--baseline 2: Course Capacity Check (Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM
    courses c
JOIN
    enrollments e
       ON c.course_id = e.course_id
      AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING
    COUNT(e.enrollment_id) > NVL(c.max_students, 0)
ORDER BY
    c.course_code;

--baseline 3: Student Name and Email Formatting Check
SELECT
    s.student_id,
    s.first_name,
    INITCAP(s.first_name) AS expected_first_name,
    s.last_name,
    INITCAP(s.last_name)  AS expected_last_name,
    s.email,
    LOWER(s.email)        AS expected_email
FROM
    students s
WHERE
    NVL(s.first_name, '~') <> NVL(INITCAP(s.first_name), '~')
    OR NVL(s.last_name, '~') <> NVL(INITCAP(s.last_name), '~')
    OR NVL(s.email, '~') <> NVL(LOWER(s.email), '~')
ORDER BY
    s.student_id;