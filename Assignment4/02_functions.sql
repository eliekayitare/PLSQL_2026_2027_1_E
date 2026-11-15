-- =========================================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END fn_letter_grade;
/

-- =========================================================
-- FUNCTION: fn_student_name
-- Purpose : returns first and last name; 'Unknown student' if the ID does not exist
-- Params  : p_student_id IN NUMBER
-- Returns : VARCHAR2
-- Rules   : None
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM students WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END fn_student_name;
/

-- =========================================================
-- FUNCTION: fn_seats_left
-- Purpose : max_students minus the number of Active enrollments; NULL if the course does not exist
-- Params  : p_course_id IN NUMBER
-- Returns : NUMBER
-- Rules   : R3
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_active FROM enrollments WHERE course_id = p_course_id AND status = 'Active';
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END fn_seats_left;
/

-- =========================================================
-- FUNCTION: fn_student_average
-- Purpose : average of the student's graded scores, 2 decimal places; NULL if nothing is graded
-- Params  : p_student_id IN NUMBER
-- Returns : NUMBER
-- Rules   : None
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    RETURN v_avg;
END fn_student_average;
/

-- =========================================================
-- FUNCTION: fn_can_enroll
-- Purpose : 'OK', or the first rule that fails, checked in order: 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE' (R1), 'COURSE NOT FOUND', 'ALREADY ENROLLED' (R2), 'COURSE FULL' (R3), 'GPA TOO LOW' (R4)
-- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2
-- Rules   : R1, R2, R3, R4
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status       students.status%TYPE;
    v_dummy        NUMBER;
    v_course_code  courses.course_code%TYPE;
    v_gpa          students.gpa%TYPE;
    v_seats        NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF UPPER(v_status) <> 'ACTIVE' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    BEGIN
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    BEGIN
        SELECT 1 INTO v_dummy FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id AND status = 'Active';
        RETURN 'ALREADY ENROLLED';
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;

    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF REGEXP_LIKE(v_course_code, '[A-Za-z]+5[0-9]{2}') AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- Let's run the select statement
SELECT 
    course_code,
    fn_seats_left(course_id) AS seats_left,
    fn_student_name(1001) AS student_name,
    fn_letter_grade(88) AS sample_grade,
    fn_student_average(1001) AS student_avg,
    fn_can_enroll(1001, course_id) AS enrollment_check
FROM courses
WHERE ROWNUM <= 1;