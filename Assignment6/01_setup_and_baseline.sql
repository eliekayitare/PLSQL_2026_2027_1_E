
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Phase 0: Setup and SQL Baseline
-- Student: Emerance Himbazwe
-- Student ID: 28769
-- ============================================================


-- ============================================================
-- PHASE 0.1: CREATE ENROLLMENT_AUDIT TABLE
-- ============================================================

CREATE TABLE ENROLLMENT_AUDIT (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1) NOT NULL,
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER,
    new_score      NUMBER,
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP,

    CONSTRAINT ck_enrollment_audit_action
        CHECK (action IN ('I', 'U', 'D'))
);


-- ============================================================
-- PHASE 0.1: CREATE ENROLLMENT_AUDIT_SEQ SEQUENCE
-- ============================================================

CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE;


-- ============================================================
-- VERIFY TABLE AND SEQUENCE CREATION
-- ============================================================

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'ENROLLMENT_AUDIT',
    'ENROLLMENT_AUDIT_SEQ'
)
ORDER BY OBJECT_TYPE;


-- ============================================================
-- PHASE 0.2: BASELINE QUERY 1 - GRADE MISMATCHES
-- Actual result: 1 row
-- ============================================================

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
        WHEN e.score IS NOT NULL THEN 'F'
        ELSE NULL
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
  AND (
      e.score IS NULL
      OR e.grade <> CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          WHEN e.score IS NOT NULL THEN 'F'
          ELSE NULL
      END
  )
ORDER BY e.enrollment_id;


-- ============================================================
-- PHASE 0.2: BASELINE QUERY 2 - COURSE CAPACITY
-- Actual result: 0 rows
-- No courses exceeded their maximum capacity.
-- ============================================================

SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(
        CASE
            WHEN e.status = 'Active' THEN 1
        END
    ) AS active_enrollments
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING COUNT(
    CASE
        WHEN e.status = 'Active' THEN 1
    END
) > c.max_students
ORDER BY c.course_code;


-- ============================================================
-- PHASE 0.2: BASELINE QUERY 3 - STUDENT FORMATTING
-- Actual result: 0 rows
-- No student formatting issues were found.
-- ============================================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE
       email <> LOWER(email)
    OR first_name <> INITCAP(first_name)
    OR last_name <> INITCAP(last_name)
ORDER BY student_id;


-- ============================================================
-- END OF PHASE 0
-- ============================================================
