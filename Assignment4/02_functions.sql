-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 4
-- Student Name: Emerance Himbazwe
-- Student ID: 28769
-- Phase 1: Functions
-- =====================================================

-- Function 1: FN_LETTER_GRADE
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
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

-- Test 1: FN_LETTER_GRADE
SELECT
    fn_letter_grade(95) AS grade_a,
    fn_letter_grade(85) AS grade_b,
    fn_letter_grade(75) AS grade_c,
    fn_letter_grade(65) AS grade_d,
    fn_letter_grade(50) AS grade_f,
    fn_letter_grade(NULL) AS null_score
FROM dual;

-- Function 2: FN_STUDENT_NAME
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN NUMBER
)
RETURN VARCHAR2
IS
    v_full_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_full_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_full_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/
-- Test 2: FN_STUDENT_NAME
SELECT
    fn_student_name(1001) AS existing_student,
    fn_student_name(9999) AS missing_student
FROM dual;

-- Function 3: FN_SEATS_LEFT
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN NUMBER
)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = 'Active';

    RETURN v_max_students - v_active_enrollments;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- Test 3: FN_SEATS_LEFT
SELECT
    fn_seats_left(101) AS existing_course,
    fn_seats_left(999) AS missing_course
FROM dual;

-- Function 4: FN_STUDENT_AVERAGE
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN NUMBER
)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id
      AND score IS NOT NULL;

    RETURN v_average;
END;
/
-- Test 4: FN_STUDENT_AVERAGE
SELECT
    fn_student_average(1001) AS existing_student,
    fn_student_average(9999) AS student_without_grades
FROM dual;


-- Function 5: FN_CAN_ENROLL
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id IN NUMBER
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_existing NUMBER;
    v_seats NUMBER;
BEGIN
    -- Check whether student exists
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check student status (R1)
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether course exists
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check duplicate enrollment (R2)
    SELECT COUNT(*)
    INTO v_existing
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_existing > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check available seats (R3)
    v_seats := fn_seats_left(p_course_id);

    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check 500-level course GPA requirement (R4)
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

-- Test 5: FN_CAN_ENROLL
SELECT
    fn_can_enroll(9999, 101) AS student_not_found,
    fn_can_enroll(1030, 999) AS course_not_found,
    fn_can_enroll(1001, 101) AS already_enrolled,
    fn_can_enroll(1004, 110) AS gpa_too_low,
    fn_can_enroll(1010, 103) AS valid_enrollment
FROM dual;