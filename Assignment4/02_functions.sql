
-- ============================================================
-- AUCA - INSY 8311: Assignment 4
-- The AUCA Registrar Module
-- Author: Djamaladine Salim
-- Student ID: 25962
-- ============================================================

-- ============================================================
-- FUNCTION 1: fn_letter_grade
-- ============================================================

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
END fn_letter_grade;
/

-- ============================================================
-- FUNCTION 2: fn_student_name
-- ============================================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN STUDENTS.STUDENT_ID%TYPE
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
END fn_student_name;
/

-- ============================================================
-- FUNCTION 3: fn_seats_left
-- ============================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN COURSES.COURSE_ID%TYPE
)
RETURN NUMBER
IS
    v_seats_left NUMBER;
BEGIN
    SELECT c.max_students -
           (
               SELECT COUNT(*)
               FROM enrollments e
               WHERE e.course_id = c.course_id
                 AND e.status = 'Active'
           )
    INTO v_seats_left
    FROM courses c
    WHERE c.course_id = p_course_id;

    RETURN v_seats_left;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ============================================================
-- FUNCTION 4: fn_student_average
-- ============================================================

CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN STUDENTS.STUDENT_ID%TYPE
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
END fn_student_average;
/

-- ============================================================
-- FUNCTION 5: fn_can_enroll
-- ============================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN STUDENTS.STUDENT_ID%TYPE,
    p_course_id  IN COURSES.COURSE_ID%TYPE
)
RETURN VARCHAR2
IS
    v_student_status STUDENTS.STATUS%TYPE;
    v_course_code    COURSES.COURSE_CODE%TYPE;
    v_student_gpa    STUDENTS.GPA%TYPE;
    v_seats_left     NUMBER;
    v_student_count  NUMBER;
    v_course_count   NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_student_count
    FROM students
    WHERE student_id = p_student_id;

    IF v_student_count = 0 THEN
        RETURN 'STUDENT NOT FOUND';
    END IF;

    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = p_student_id;

    IF NVL(v_student_status, 'UNKNOWN') <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    SELECT COUNT(*)
    INTO v_course_count
    FROM courses
    WHERE course_id = p_course_id;

    IF v_course_count = 0 THEN
        RETURN 'COURSE NOT FOUND';
    END IF;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_course_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_course_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_student_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';

END fn_can_enroll;
/

-- ============================================================
-- TEST FUNCTION 1: fn_letter_grade
-- ============================================================

SELECT fn_letter_grade(95) AS GRADE FROM DUAL;
SELECT fn_letter_grade(85) AS GRADE FROM DUAL;
SELECT fn_letter_grade(75) AS GRADE FROM DUAL;
SELECT fn_letter_grade(65) AS GRADE FROM DUAL;
SELECT fn_letter_grade(45) AS GRADE FROM DUAL;
SELECT fn_letter_grade(NULL) AS GRADE FROM DUAL;

-- ============================================================
-- TEST FUNCTION 2: fn_student_name
-- ============================================================

SELECT fn_student_name(1001) AS STUDENT_NAME FROM DUAL;
SELECT fn_student_name(9999) AS STUDENT_NAME FROM DUAL;

-- ============================================================
-- TEST FUNCTION 3: fn_seats_left
-- ============================================================

SELECT COURSE_CODE,
       MAX_STUDENTS,
       fn_seats_left(COURSE_ID) AS SEATS_LEFT
FROM COURSES
WHERE COURSE_CODE = 'CS101';

SELECT fn_seats_left(999999) AS SEATS_LEFT FROM DUAL;

-- ============================================================
-- TEST FUNCTION 4: fn_student_average
-- ============================================================

SELECT fn_student_average(1001) AS AVERAGE_SCORE FROM DUAL;
SELECT fn_student_average(9999) AS AVERAGE_SCORE FROM DUAL;

-- ============================================================
-- TEST FUNCTION 5: fn_can_enroll
-- ============================================================

SELECT fn_can_enroll(1010, 103) AS RESULT FROM DUAL;

SELECT fn_can_enroll(1001, 101) AS RESULT FROM DUAL;

SELECT fn_can_enroll(1016, 110) AS RESULT FROM DUAL;

SELECT fn_can_enroll(1049, 104) AS RESULT FROM DUAL;

SELECT fn_can_enroll(1020, 115) AS RESULT FROM DUAL;

SELECT fn_can_enroll(9999, 101) AS RESULT FROM DUAL;

SELECT fn_can_enroll(1030, 999) AS RESULT FROM DUAL;

-- ============================================================
-- VERIFY ALL FIVE FUNCTIONS
-- ============================================================

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'FUNCTION'
AND OBJECT_NAME IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL'
)
ORDER BY OBJECT_NAME;

-- ============================================================
-- CHECK FUNCTION COMPILATION ERRORS
-- ============================================================

SELECT NAME, TYPE, LINE, POSITION, TEXT
FROM USER_ERRORS
WHERE TYPE = 'FUNCTION'
AND NAME IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL'
)
ORDER BY NAME, SEQUENCE;