
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Phase 0: Setup and SQL Baseline
-- Author: Kevin Manzi | ID: 28242
-- ============================================================

-- ============================================================
-- 0.1 CREATE ENROLLMENT_AUDIT TABLE
-- Purpose: Store the old and new values whenever an enrollment
--          is inserted, updated or deleted.
-- ============================================================

CREATE TABLE enrollment_audit AS
SELECT
    CAST(enrollment_id AS NUMBER) AS audit_id,
    enrollment_id,
    student_id,
    course_id,
    CAST(NULL AS CHAR(1)) AS action,
    status AS old_status,
    status AS new_status,
    score AS old_score,
    score AS new_score,
    grade AS old_grade,
    grade AS new_grade,
    CAST(NULL AS VARCHAR2(30)) AS changed_by,
    CAST(NULL AS TIMESTAMP) AS changed_at
FROM enrollments
WHERE 1 = 0;


-- Primary key
ALTER TABLE enrollment_audit
ADD CONSTRAINT pk_enrollment_audit
PRIMARY KEY (audit_id);


-- Restrict action to I, U or D
ALTER TABLE enrollment_audit
ADD CONSTRAINT chk_enrollment_audit_action
CHECK (action IN ('I', 'U', 'D'));


-- Default values
ALTER TABLE enrollment_audit
MODIFY (
    changed_by DEFAULT USER,
    changed_at DEFAULT SYSTIMESTAMP
);


-- ============================================================
-- 0.2 CREATE ENROLLMENT_AUDIT_SEQ
-- Purpose: Generate unique audit IDs.
-- ============================================================

CREATE SEQUENCE enrollment_audit_seq
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;


-- ============================================================
-- 0.3 BASELINE QUERY 1: GRADE MISMATCHES
-- Purpose: Identify graded enrollments whose stored grade
--          does not match the grade calculated from the score.
-- Rule: R5
-- ============================================================

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '?') <>
      NVL(
          CASE
              WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
              WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
              WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
              WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
              ELSE 'F'
          END,
          '?'
      )
ORDER BY e.enrollment_id;


-- ============================================================
-- 0.4 BASELINE QUERY 2: COURSE CAPACITY VIOLATIONS
-- Purpose: Identify courses whose Active enrollments exceed
--          their maximum student capacity.
-- Rule: R4
-- ============================================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
WHERE UPPER(TRIM(e.status)) = 'ACTIVE'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;


-- ============================================================
-- 0.5 BASELINE QUERY 3: STUDENT FORMATTING CHECK
-- Purpose: Identify students whose emails are not lowercase
--          or whose first and last names are not proper case.
-- Rule: R1
-- ============================================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> TRIM(first_name)
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name <> TRIM(last_name)
   OR last_name <> INITCAP(TRIM(last_name))
ORDER BY student_id;


-- ============================================================
-- END OF PHASE 0
-- ============================================================
