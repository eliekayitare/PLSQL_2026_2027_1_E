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


-- ==============================================================================================
-- PHASE 1: HELPER FUNCTIONS
-- ==============================================================================================

-- ==============================================================================
-- FUNCTION: fn_letter_grade
-- Purpose: converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns: VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules  : R6
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
        RETURN 'A';
    ELSIF p_score >= 80 THEN
        RETURN 'B';
    ELSIF p_score >= 70 THEN
        RETURN 'C';
    ELSIF p_score >= 60 THEN
        RETURN 'D';
    ELSE
        RETURN 'F';
    END IF;
END;
/

-- ==============================================================================
-- FUNCTION: fn_student_name
-- Purpose: returns the student's full name
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: VARCHAR2 (first and last name), or 'Unknown student'
-- Rules  : None specific
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE)
RETURN VARCHAR2
IS
    v_full_name VARCHAR2(150);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_full_name
    FROM students
    WHERE student_id = p_student_id;
    
    RETURN v_full_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- ==============================================================================
-- FUNCTION: fn_seats_left
-- Purpose: calculates remaining capacity in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns: NUMBER (max_students - active enrollments), or NULL if not found
-- Rules  : R3
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_enrollments NUMBER;
BEGIN
  
    SELECT max_students INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

 
    SELECT COUNT(*) INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id AND status = 'Active';

    RETURN v_max_students - v_active_enrollments;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- ==============================================================================
-- FUNCTION: fn_student_average
-- Purpose: calculates the average of a student's graded scores
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: NUMBER (average score, 2 decimal places), or NULL
-- Rules  : R7
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================
CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN students.student_id%TYPE)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
   
    SELECT ROUND(AVG(score), 2) INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id;
    
    RETURN v_average;
END fn_student_average;
/
-- ==============================================================================
-- FUNCTION: fn_seats_left
-- Purpose: calculates remaining capacity in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns: NUMBER (max_students - active enrollments), or NULL if not found
-- Rules  : R3
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    SELECT max_students INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*) INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id AND status = 'Active';

    RETURN v_max_students - v_active_enrollments;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/


-- ==============================================================================
-- FUNCTION: fn_can_enroll
-- Purpose: validates if a student is allowed to enroll in a course
-- Params : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE
-- Returns: VARCHAR2 ('OK' or the first failure reason)
-- Rules  : R1, R2, R3, R4
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_enrollment_count NUMBER;
    v_seats_left NUMBER;
    v_course_level CHAR(1);
BEGIN
   
    BEGIN
        SELECT status, NVL(gpa, 0) INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;
    
    IF v_student_status != 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

   
    BEGIN
        SELECT course_code INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_enrollment_count
    FROM enrollments
    WHERE student_id = p_student_id AND course_id = p_course_id;
    
    IF v_enrollment_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    v_seats_left := fn_seats_left(p_course_id);
    IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    v_course_level := REGEXP_SUBSTR(v_course_code, '[0-9]');
    IF v_course_level = '5' AND v_student_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

-- ==============================================================================
-- Test Query
-- Purpose: Calls each function at least once on real rows to prove they work in SQL
-- ==============================================================================
SELECT 
    fn_student_name(e.student_id) AS student_name,
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    e.score,
    fn_letter_grade(e.score) AS grade,
    fn_student_average(e.student_id) AS student_avg,
    fn_can_enroll(e.student_id, c.course_id) AS enrollment_check
FROM enrollments e
JOIN courses c ON e.course_id = c.course_id
FETCH FIRST 10 ROWS ONLY;
-- The Result is documented in PDF REPORT






