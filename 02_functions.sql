-- Query : 02_functions.sql
-- This Query will : This will be able to Creates the 5 helper functions for the Registrar Module
-- 1. fn_letter_grade
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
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
END fn_letter_grade;
/
-- 2. fn_student_name in the databse 
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name 
    INTO v_name 
    FROM students 
    WHERE student_id = p_student_id;
    
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/
-- 3. fn_seats_left in the database 
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max 
    FROM courses 
    WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_active 
    FROM enrollments 
    WHERE course_id = p_course_id AND status = 'Active';
    
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/
-- 4. fn_student_average in the database 
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) 
    INTO v_avg 
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    
    RETURN v_avg;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_student_average;
/
-- 5. fn_can_enroll in the  database 
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status    students.status%TYPE;
    v_count     NUMBER;
    v_course_ex NUMBER;
    v_code      courses.course_code%TYPE;
    v_gpa       students.gpa%TYPE;
BEGIN
 -- This Check if the Student Exists & Status in database
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa 
        FROM students 
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;
    
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;
    
    -- Check Course Exists in the database 
    BEGIN
        SELECT course_code INTO v_code 
        FROM courses 
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;
    
    -- Checking  Already Enrolled in the database 
    SELECT COUNT(*) INTO v_count 
    FROM enrollments 
    WHERE student_id = p_student_id AND course_id = p_course_id AND status = 'Active';
    
    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;
    
    -- Checking the Course Full (using fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;
    -- Check GPA for 500-level courses (this will be first digit is 5)
    IF SUBSTR(v_code, 3, 1) = '5' OR SUBSTR(v_code, -3, 1) = '5' THEN 
        IF NVL(v_gpa, 0) < 3.0 THEN
            RETURN 'GPA TOO LOW';
        END IF;
    END IF;
    
    RETURN 'OK';
END fn_can_enroll;
/
-- SELECT test statement proving helper functions work in SQL
SELECT 
    c.course_code,
    fn_seats_left(c.course_id) AS seats_available,
    fn_letter_grade(85) AS sample_grade
FROM courses c 
WHERE ROWNUM <= 3;
SELECT 
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    fn_letter_grade(88) AS test_letter_grade,
    fn_student_name(1001) AS test_student_name,
    fn_student_average(1001) AS test_student_avg,
    fn_can_enroll(1001, c.course_id) AS test_can_enroll
FROM courses c
WHERE ROWNUM = 1;
