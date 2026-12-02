-- Assignment 6 - Phase 0: Setup and SQL Baseline
-- Name: Ghislaine Isimbi
-- Student ID: 28036

PROMPT Phase 0.1 - Create the enrollment audit table

CREATE TABLE enrollment_audit (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1) NOT NULL
                   CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
);

--PROMPT Phase 0.1 - Create the enrollment audit sequence

CREATE SEQUENCE enrollment_audit_seq
    START WITH 1
    INCREMENT BY 1;

PROMPT Phase 0.2 - Baseline 1: Grade mismatches

WITH rounded_scores AS (
    SELECT enrollment_id, student_id, course_id, score, grade,
           ROUND(score * 2) / 2 AS rounded_score
    FROM enrollments
    WHERE score IS NOT NULL
),
expected_grades AS (
    SELECT enrollment_id, student_id, course_id, score, grade,
           CASE
               WHEN rounded_score >= 90 THEN 'A'
               WHEN rounded_score >= 80 THEN 'B'
               WHEN rounded_score >= 70 THEN 'C'
               WHEN rounded_score >= 60 THEN 'D'
               ELSE 'F'
           END AS correct_grade
    FROM rounded_scores
)
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       e.correct_grade
FROM expected_grades e
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id
WHERE e.grade IS NULL OR e.grade <> e.correct_grade
ORDER BY e.enrollment_id;

PROMPT Phase 0.2 - Baseline 2: Courses over capacity

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_id;

PROMPT Phase 0.2 - Baseline 3: Student formatting issues

SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
ORDER BY student_id;