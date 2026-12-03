-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- PURPOSE : Phase 0 - Create ENROLLMENT_AUDIT table, ENROLLMENT_AUDIT_SEQ,
--           and run baseline data cleanliness queries before triggers exist.
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 0.1 Create ENROLLMENT_AUDIT table and ENROLLMENT_AUDIT_SEQ sequence
-- ----------------------------------------------------------------------------
CREATE TABLE enrollment_audit (
    audit_id      NUMBER        CONSTRAINT pk_enrollment_audit PRIMARY KEY,
    enrollment_id NUMBER,
    student_id    NUMBER,
    course_id     NUMBER,
    action        CHAR(1)       NOT NULL
                                CONSTRAINT chk_enr_audit_action CHECK (action IN ('I', 'U', 'D')),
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

-- Verify table and sequence creation
DESC enrollment_audit;
SELECT sequence_name, min_value, increment_by, last_number
  FROM user_sequences
 WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- ----------------------------------------------------------------------------
-- 0.2 SQL Baseline Queries (Run before any triggers are created)
-- ----------------------------------------------------------------------------

-- Query 1: Grade mismatches (graded enrollments where stored grade != R5 grade)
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
    END AS correct_grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses  c ON e.course_id  = c.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') <> CASE
                               WHEN e.score >= 90 THEN 'A'
                               WHEN e.score >= 80 THEN 'B'
                               WHEN e.score >= 70 THEN 'C'
                               WHEN e.score >= 60 THEN 'D'
                               ELSE 'F'
                           END
ORDER BY e.enrollment_id;

-- Query 2: Capacity check (courses with Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;

-- Query 3: Formatting check (email not lowercase or first/last name not proper case)
SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
ORDER BY student_id;