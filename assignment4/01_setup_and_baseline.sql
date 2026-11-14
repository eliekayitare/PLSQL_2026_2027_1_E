===========================================
-- The log table and a sequence
===========================================

CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1 INCREMENT BY 1; 

CREATE TABLE REGISTRAR_LOG (
log_id NUMBER PRIMARY KEY,action VARCHAR2(30) NOT NULL,
student_id NUMBER,course_id NUMBER,
details VARCHAR2(400),
logged_by VARCHAR2(30) DEFAULT USER,
logged_at DATE DEFAULT SYSDATE,
CONSTRAINT chk_registrar_action
CHECK (action IN (
'ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE')));

===========================================
-- 2.BASELINE QUERIES
===========================================

-- query A: Course capacity overview

SELECT c.course_code,c.course_name,c.max_students,
COUNT(e.enrollment_id) AS active_enrollments,
c.max_students - COUNT(e.enrollment_id) AS seats_left,
ROUND(COUNT(e.enrollment_id) * 100 / NULLIF(c.max_students, 0), 1) AS fill_rate
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id AND e.status = 'Active'
GROUP BY c.course_code,c.course_name,c.max_students
ORDER BY fill_rate DESC NULLS LAST;

--we were need to see maximum capacity, 
active enrollments, remaining seats and fill rate.

-- query B: Check student GPA

SELECT s.student_id,s.first_name,s.last_name,s.gpa AS stored_gpa,
ROUND(LEAST(AVG(e.score) / 25, 4), 2)AS calculated_gpa
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id,s.first_name,s.last_name,s.gpa
HAVING ABS(s.gpa - ROUND(LEAST(AVG(e.score) / 25, 4), 2)) > 0.5;

-- We were need to find students whose stored GPA differs 
by more than 0.5 from the GPA calculated under rule R7.

-- query C: Students waiting for grades

SELECT s.student_id,s.first_name,s.last_name,
(SELECT COUNT(*)FROM enrollments e 
WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_courses
FROM students s WHERE EXISTS ( SELECT 1 FROM enrollments e
WHERE e.student_id = s.student_id AND e.score IS NULL);

--Find students who have at least one enroll without a score 
and count their ungraded courses.
