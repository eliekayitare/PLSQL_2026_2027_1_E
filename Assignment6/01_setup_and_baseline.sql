-- ===========================================
-- ASSIGNMENT : 6
-- FILE : 01_setup_and_baseline.sql
-- PHASE : 0 - SETUP AND SQL BASELINE
-- SECTION : 0.1 - AUDIT TABLE AND SEQUENCE
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================


-- ===========================================
-- TABLE : ENROLLMENT_AUDIT
-- Purpose : Store a history of enrollment changes.
-- Rules : R7
-- ===========================================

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


-- ===========================================
-- SEQUENCE : ENROLLMENT_AUDIT_SEQ
-- Purpose : Generate unique audit record IDs.
-- ===========================================

CREATE SEQUENCE enrollment_audit_seq
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;


-- ===========================================
-- END OF SECTION 0.1
-- ===========================================

-- ===========================================
-- QUERY 1 : GRADE MISMATCHES
-- Purpose : Identify enrollments with incorrect grades.
-- Rule : R5
-- ===========================================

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
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id

WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'NULL') <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END

ORDER BY e.enrollment_id;

-- ===========================================
-- QUERY 2 : COURSE CAPACITY CHECK
-- Purpose : Identify courses exceeding their capacity.
-- Rule : R4
-- ===========================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments

FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id

WHERE e.status = 'Active'

GROUP BY
    c.course_id,
    c.course_code,
    c.max_students

HAVING COUNT(e.enrollment_id) > c.max_students

ORDER BY c.course_code;

-- ===========================================
-- QUERY 3 : STUDENT FORMATTING CHECK
-- Purpose : Identify incorrectly formatted student records.
-- Rule : R1
-- ===========================================

SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(TRIM(email))
ORDER BY student_id;