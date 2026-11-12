-- ===========================================
-- PHASE 0: Setup and SQL baseline
-- Task 0.1: REGISTRAR_LOG table and sequence
-- Author : Niyonkuru Aime Theotime | ID: 20251SEN078
-- PURPOSE: Phase 0 - Setting up REGISTRAR_LOG table, sequence, constraints, 
--          and the baseline analytical queries for the AUCA Registrar Module.
-- ===========================================

BEGIN
EXECUTE IMMEDIATE 'DROP TABLE registrar_log';
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE != -942 THEN RAISE; END IF;
END;
/
BEGIN
EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE != -2289 THEN RAISE; END IF;
END;
/

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;
CREATE TABLE registrar_log (
log_id NUMBER PRIMARY KEY,
action VARCHAR2(30) NOT NULL,
student_id  NUMBER,
course_id NUMBER,
details VARCHAR2(400),
logged_by VARCHAR2(30)  DEFAULT USER,
logged_at DATE DEFAULT SYSDATE,
CONSTRAINT ck_registrar_log_action
CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);
-- ===========================================
-- PHASE 0 | Task 0.2 (a): Capacity overview
-- Purpose : for every course show seats, Active enrollments, seats left and fill rate
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
SELECT c.course_code, c.course_name, c.max_students,
COUNT(e.enrollment_id) AS active_enrollments,
c.max_students - COUNT(e.enrollment_id) AS seats_left,
ROUND(COUNT(e.enrollment_id) / NULLIF(c.max_students, 0) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e
ON e.course_id = c.course_id
AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;
-- ===========================================
-- PHASE 0 | Task 0.2 (b): GPA check
-- Purpose : students whose stored GPA differs by more than 0.5 from the R7 GPA
-- Rules   : R7 (GPA = average graded score / 25, 2 decimals, max 4.00)
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
SELECT s.student_id,
s.first_name || ' ' || s.last_name AS student_name,
s.gpa AS stored_gpa,
LEAST(ROUND(AVG(e.score) / 25, 2), 4) AS calculated_gpa
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) > 0.5
ORDER BY s.student_id;
-- ===========================================
-- PHASE 0 | Task 0.2 (c): Waiting for grades
-- Purpose : students with at least one enrollment that has no score yet
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
SELECT s.student_id,
s.first_name || ' ' || s.last_name AS student_name,
(SELECT COUNT(*) FROM enrollments e
WHERE e.student_id = s.student_id
AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (SELECT 1
FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL)
ORDER BY ungraded_courses DESC, s.student_id;