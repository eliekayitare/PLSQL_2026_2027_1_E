
-- ===========================================
-- AUCA REGISTRAR MODULE
-- PHASE 1: HELPER FUNCTIONS
-- Author: Mazimpaka Ikirezi Ora Lesly
-- Student ID: 27802
-- ===========================================


-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score into a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL
-- Rules   : R6
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade(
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


-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 or Unknown student
-- Rules   : None
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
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
-- Purpose : Calculates available course seats
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER or NULL if course not found
-- Rules   : R3
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left(
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students
    INTO v_max
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active
    FROM enrollments
    WHERE course_id = p_course_id
    AND status = 'Active';

    RETURN v_max - v_active;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates average graded score
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER or NULL if no graded courses
-- Rules   : R7
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_average(
    p_student_id IN students.student_id%TYPE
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


-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 (OK or first failed rule)
-- Rules   : R1, R2, R3, R4
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count NUMBER;
    v_course_number VARCHAR2(20);
BEGIN
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status IS NULL OR v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    v_course_number := REGEXP_SUBSTR(v_course_code, '[0-9]+');

    IF SUBSTR(v_course_number, 1, 1) = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/


-- ===========================================
-- TEST ALL FIVE FUNCTIONS
-- ===========================================

SELECT
    e.student_id,
    fn_letter_grade(e.score) AS letter_grade,
    fn_student_name(e.student_id) AS student_name,
    fn_seats_left(e.course_id) AS seats_left,
    fn_student_average(e.student_id) AS average_score,
    fn_can_enroll(e.student_id, e.course_id) AS enrollment_check
FROM enrollments e
WHERE ROWNUM <= 5;


-- ===========================================
-- VERIFY FUNCTIONS
-- ===========================================

SELECT object_name, status
FROM user_objects
WHERE object_type = 'FUNCTION'
AND object_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL'
)
ORDER BY object_name;


-- ===========================================
-- END OF PHASE 1
-- ===========================================
