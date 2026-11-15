SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 1: Helper Functions
-- STUDENT : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID:28210
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN 
        RETURN NULL; 
    END IF;
    
    CASE
        WHEN p_score >= 90 THEN RETURN 'A';
        WHEN p_score >= 80 THEN RETURN 'B';
        WHEN p_score >= 70 THEN RETURN 'C';
        WHEN p_score >= 60 THEN RETURN 'D';
        ELSE RETURN 'F';
    END CASE;
END;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params : p_student_id IN NUMBER
-- Returns : VARCHAR2, or 'Unknown student' if ID does not exist
-- Rules : None
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID:28210
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name 
    FROM students 
    WHERE student_id = p_student_id;
    
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN 
        RETURN 'Unknown student';
END;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : returns max_students minus the number of Active enrollments
-- Params : p_course_id IN NUMBER
-- Returns : NUMBER, or NULL if course does not exist
-- Rules : R3
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID:28210
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
    v_max NUMBER;
    v_enrolled NUMBER;
BEGIN
    SELECT max_students INTO v_max 
    FROM courses 
    WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_enrolled 
    FROM enrollments 
    WHERE course_id = p_course_id AND status = 'Active';
    
    RETURN v_max - v_enrolled;
EXCEPTION
    WHEN NO_DATA_FOUND THEN 
        RETURN NULL;
END;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : returns the average of a student's graded scores
-- Params : p_student_id IN NUMBER
-- Returns : NUMBER (2 decimal places), or NULL if nothing is graded
-- Rules : None
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID:28210
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN NUMBER) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg 
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    
    RETURN v_avg;
END;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks if a student can enroll in a course
-- Params : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2 ('OK' or the reason it failed)
-- Rules : R1, R2, R3, R4
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID:28210
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count NUMBER;
    v_seats NUMBER;
BEGIN
    -- Rule: Student exists?
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa 
        FROM students 
        WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    -- Rule R1: Student Active?
    IF v_status != 'Active' THEN 
        RETURN 'STUDENT NOT ACTIVE'; 
    END IF;

    -- Rule: Course exists?
    BEGIN
        SELECT course_code INTO v_course_code 
        FROM courses 
        WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    -- Rule R2: Already enrolled?
    SELECT COUNT(*) INTO v_count 
    FROM enrollments 
    WHERE student_id = p_student_id AND course_id = p_course_id;
    
    IF v_count > 0 THEN 
        RETURN 'ALREADY ENROLLED'; 
    END IF;

    -- Rule R3: Course full? (Using our helper function!)
    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN 
        RETURN 'COURSE FULL'; 
    END IF;

    -- Rule R4: 500-level course GPA check (Checks if 3rd character is '5')
    IF SUBSTR(v_course_code, 3, 1) = '5' AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    -- If all checks pass:
    RETURN 'OK';
END;
/

-- ===========================================
-- TEST QUERY FOR PHASE 1
-- Calls every function on real data
-- ===========================================
SELECT c.course_code,
       fn_seats_left(c.course_id) AS seats_left,
       fn_student_name(1099) AS student_name_test,
       fn_student_average(1099) AS avg_score_test,
       fn_letter_grade(87.3) AS letter_grade_test,
       fn_can_enroll(1099, c.course_id) AS enroll_status
FROM courses c
WHERE ROWNUM <= 5;


