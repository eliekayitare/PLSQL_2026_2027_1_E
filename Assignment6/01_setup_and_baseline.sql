-- ===========================================
-- FILE    : 01_setup_and_baseline.sql
-- PHASE   : Phase 0 - Setup and SQL Baseline
-- RULES   : R1, R4, R5, R7
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================

-- ===========================================
-- OBJECT  : ENROLLMENT_AUDIT & ENROLLMENT_AUDIT_SEQ
-- PHASE   : Phase 0.1 - Audit Table & Sequence
-- RULES   : R7
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit CASCADE CONSTRAINTS';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE <> -942 THEN
            RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE <> -2289 THEN
            RAISE;
        END IF;
END;
/

CREATE TABLE enrollment_audit (
    audit_id      NUMBER        CONSTRAINT pk_enrollment_audit PRIMARY KEY,
    enrollment_id NUMBER        NOT NULL,
    student_id    NUMBER        NOT NULL,
    course_id     NUMBER        NOT NULL,
    action        CHAR(1)       NOT NULL
                                CONSTRAINT chk_enr_audit_action
                                CHECK (action IN ('I', 'U', 'D')),
    old_status    VARCHAR2(20),
    new_status    VARCHAR2(20),
    old_score     NUMBER(5,2),
    new_score     NUMBER(5,2),
    old_grade     VARCHAR2(2),
    new_grade     VARCHAR2(2),
    changed_by    VARCHAR2(30)  DEFAULT USER NOT NULL,
    changed_at    TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE SEQUENCE enrollment_audit_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

-- ===========================================
-- QUERY   : Baseline 1 - Grade Mismatches
-- PHASE   : Phase 0.2 - SQL Baseline
-- RULES   : R5
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
PROMPT === BASELINE 1: GRADE MISMATCHES ===
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score IS NULL THEN NULL
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '#') <> NVL(
        CASE
            WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
            WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
            WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
            WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
            ELSE 'F'
        END, '#'
      )
ORDER BY e.enrollment_id;

-- ===========================================
-- QUERY   : Baseline 2 - Capacity Check
-- PHASE   : Phase 0.2 - SQL Baseline
-- RULES   : R4
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
PROMPT === BASELINE 2: CAPACITY CHECK ===
SELECT
    c.course_id,
    c.course_code,
    c.max_capacity,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_capacity
HAVING COUNT(e.enrollment_id) > c.max_capacity
ORDER BY c.course_id;

-- ===========================================
-- QUERY   : Baseline 3 - Formatting Check
-- PHASE   : Phase 0.2 - SQL Baseline
-- RULES   : R1
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
PROMPT === BASELINE 3: FORMATTING CHECK ===
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name  <> INITCAP(TRIM(last_name))
ORDER BY student_id;