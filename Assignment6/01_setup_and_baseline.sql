
-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Phase 0.1: Audit Table and Sequence
-- Author: Mugisha Francois
-- ID: 20251SEN149
-- =====================================================

-- Create the table that stores enrollment changes
CREATE TABLE enrollment_audit (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1) CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- Generate unique audit IDs automatically
CREATE SEQUENCE enrollment_audit_seq
START WITH 1
INCREMENT BY 1
NOCACHE;

--0.2. SQL baseline
-- Grade mismatches

SELECT
    enrollment_id,
    score,
    grade AS recorded_grade,
    CASE
        WHEN score >= 90 THEN 'A'
        WHEN score >= 80 THEN 'B'
        WHEN score >= 70 THEN 'C'
        WHEN score >= 60 THEN 'D'
        WHEN score IS NOT NULL THEN 'F'
        ELSE NULL
    END AS expected_grade
FROM enrollments
WHERE NVL(grade, '~') <>
      NVL(
          CASE
              WHEN score >= 90 THEN 'A'
              WHEN score >= 80 THEN 'B'
              WHEN score >= 70 THEN 'C'
              WHEN score >= 60 THEN 'D'
              WHEN score IS NOT NULL THEN 'F'
              ELSE NULL
          END,
          '~'
      );

--check for course capacity violation
SELECT
    c.course_id,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

-- Formatting check
SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR (email IS NOT NULL AND email <> LOWER(TRIM(email)));