-- ============================================================
-- ASSIGNMENT 4 - PHASE 0: SETUP AND SQL BASELINE
-- Author: Ngarambe Owen Bruno | ID: 28038
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 220;
SET PAGESIZE 100;

-- ===========================================
-- TABLE: registrar_log
-- Purpose : records enrollment, score and GPA activity
-- Rules   : R8
-- Author  : Ngarambe Owen Bruno | ID: 28038
-- ===========================================
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT registrar_log_action_ck CHECK (
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                   'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

CREATE SEQUENCE registrar_log_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE;

-- ===========================================
-- BASELINE 1: Course Capacity Overview
-- Purpose : shows active enrollment and available seats
-- Rules   : R3
-- Author  : Ngarambe Owen Bruno | ID: 28038
-- ===========================================
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
       c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
       ROUND(
           COUNT(CASE WHEN e.status = 'Active' THEN 1 END)
           / NULLIF(c.max_students, 0) * 100,
           1
       ) AS fill_rate
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate DESC NULLS LAST, c.course_code;

-- ===========================================
-- BASELINE 2: Stored GPA Check
-- Purpose : compares stored GPA with the GPA required by R7
-- Rules   : R7
-- Author  : Ngarambe Owen Bruno | ID: 28038
-- ===========================================
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa AS stored_gpa,
       LEAST(4, ROUND(AVG(e.score) / 25, 2)) AS calculated_gpa
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(4, ROUND(AVG(e.score) / 25, 2))) > 0.5
ORDER BY s.student_id;

-- ===========================================
-- BASELINE 3: Students Waiting for Grades
-- Purpose : lists students with one or more ungraded courses
-- Author  : Ngarambe Owen Bruno | ID: 28038
-- ===========================================
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*)
          FROM enrollments e
         WHERE e.student_id = s.student_id
           AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
      FROM enrollments e
     WHERE e.student_id = s.student_id
       AND e.score IS NULL
)
ORDER BY s.student_id;

