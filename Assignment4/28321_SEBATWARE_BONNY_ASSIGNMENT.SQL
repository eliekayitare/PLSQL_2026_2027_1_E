--===============================================================================================
--    NAME:SEBATWARE BONNY ID: 28321 ASSIGNMENT 4
--===============================================================================================

-- ----------------------------------------------------------------------------------------------
-- 0.1 The log Table and sequence 
-- ----------------------------------------------------------------------------------------------

CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1;

CREATE TABLE REGISTRAR_LOG(
log_id NUMBER PRIMARY KEY,
action VARCHAR2(30) NOT NULL,
student_id NUMBER,
course_id NUMBER,
details VARCHAR2(400),
logged_by VARCHAR2(30) DEFAULT USER,
logged_at DATE DEFAULT SYSDATE,
CONSTRAINT chk_registrar_action CHECK (action IN('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))

);

-- ----------------------------------------------------------------------------------------------
-- 0.2 SQL BaseLine Queries
-- ----------------------------------------------------------------------------------------------
-- QUERY 1: Capacity Over View
-- It shows all courses, active enrollments, seats left and fill rate percentage. The courses are ordered by fill rate percentage in descending order.
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
    ROUND((COUNT(CASE WHEN e.status = 'Active' THEN 1 END) / c.max_students) * 100, 1) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY 
    c.course_code, 
    c.course_name, 
    c.max_students
ORDER BY fill_rate_percent DESC NULLS LAST;

--QUERY 2: Student GPA Check
 --Basing on R7
SELECT 
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY 
    s.student_id, 
    s.first_name, 
    s.last_name, 
    s.gpa
HAVING ABS(NVL(s.gpa, 0) - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)) > 0.5;

-- QUERY 3: Waiting for grades
-- Student with atleast one ungraded course, using subquery instead of joins
SELECT 
    s.student_id,
    s.first_name,
    s.last_name,
    (SELECT COUNT(*) 
     FROM enrollments e 
     WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
);
