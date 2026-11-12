-- =====================================================
-- 1. FUNCTION: fn_letter_grade
-- Purpose : Converts a score into a letter grade.
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A, B, C, D, F), or NULL
-- Rules   : R6
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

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
-- =====================================================
-- 2. FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (First name and last name)
--           or 'Unknown student' if not found.
-- Rules   : Supports R1, R2, R4
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_full_name VARCHAR2(100);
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
-- =====================================================
-- 3. FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course.
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (Available seats), or NULL if
--           the course does not exist.
-- Rules   : R3
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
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
END fn_seats_left;
/
-- =====================================================
-- 4. FUNCTION: fn_student_average
-- Purpose : Calculates the average score of a student.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (Average score rounded to 2 decimals)
--           or NULL if the student has no graded courses.
-- Rules   : R7
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE FUNCTION fn_student_average (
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
END fn_student_average;
/
-- =====================================================
-- 5. FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll in a course.
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 (OK or the first failed rule)
-- Rules   : R1, R2, R3, R4
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_enrollment_count NUMBER;
BEGIN
    -- Check whether the student exists
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check whether the student is active
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether the course exists
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check for duplicate enrollment
    SELECT COUNT(*)
    INTO v_enrollment_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_enrollment_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check available seats using fn_seats_left
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check GPA requirement for 500-level courses
    IF SUBSTR(v_course_code, 3, 1) = '5'
       AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/
-- =====================================================
-- 6. TESTING: HELPER FUNCTIONS
-- Purpose : Test all five helper functions using SQL.
-- =====================================================

-- Test 1: FN_LETTER_GRADE
SELECT
    score,
    fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE score IS NOT NULL
  AND ROWNUM <= 5;


-- Test 2: FN_STUDENT_NAME
SELECT
    student_id,
    fn_student_name(student_id) AS student_name
FROM students
WHERE ROWNUM <=5;


-- Test 3: FN_SEATS_LEFT
SELECT
    course_code,
    fn_seats_left(course_id) AS seats_left
FROM courses;


-- Test 4: FN_STUDENT_AVERAGE
SELECT
    student_id,
    fn_student_average(student_id) AS average_score
FROM students
WHERE ROWNUM <=5;


-- Test 5: FN_CAN_ENROLL
SELECT
    student_id,
    course_id,
    fn_can_enroll(student_id, course_id) AS enrollment_status
FROM enrollments
WHERE ROWNUM <=5;