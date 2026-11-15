-- =========================================
-- FUNCTION: fn_letter_grade
-- Purpose: Converts a score into a letter grade.
-- Parameter: p_score IN NUMBER
-- Returns: A, B, C, D, F or NULL.
-- Rules: R6
-- =========================================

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

-- =========================================
-- FUNCTION: fn_student_name
-- Purpose: Returns a student's full name.
-- Parameter: p_student_id IN students.student_id%TYPE
-- Returns: Student's full name or 'Unknown student'.
-- Rules: R1
-- =========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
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
END;
/

-- =========================================
-- FUNCTION: fn_seats_left
-- Purpose: Calculates the remaining seats in a course.
-- Parameter: p_course_id IN courses.course_id%TYPE
-- Returns: Number of available seats or NULL if course is not found.
-- Rules: R3
-- =========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max NUMBER;
    v_count NUMBER;
BEGIN
    SELECT max_students
    INTO v_max
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE course_id = p_course_id
    AND status = 'Active';

    RETURN v_max - v_count;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- =========================================
-- FUNCTION: fn_student_average
-- Purpose: Calculates the average of a student's graded scores.
-- Parameter: p_student_id IN students.student_id%TYPE
-- Returns: Average score rounded to 2 decimal places, or NULL if no graded courses.
-- Rules: R7
-- =========================================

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
END;
/

-- =========================================
-- FUNCTION: fn_can_enroll
-- Purpose: Checks whether a student can enroll in a course.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
--   p_course_id IN courses.course_id%TYPE
-- Returns: 'OK' or a reason for rejection.
-- Rules: R1, R2, R3, R4
-- =========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count NUMBER;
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

    IF v_status <> 'Active' THEN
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

    IF REGEXP_LIKE(v_course_code, '5[0-9]{2}$')
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

-- =========================================
-- TEST: FUNCTIONS
-- Purpose: Checks that the functions return the expected information.
-- =========================================

SELECT
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    s.student_id,
    fn_student_name(s.student_id) AS student_name,
    fn_student_average(s.student_id) AS student_average,
    fn_can_enroll(s.student_id, c.course_id) AS can_enroll,
    fn_letter_grade(87.3) AS sample_grade
FROM courses c, students s
WHERE ROWNUM <= 10;

-- =========================================
-- CHECK: FUNCTION STATUS
-- Purpose: Confirms that all five functions were created successfully.
-- =========================================

SELECT
    object_name,
    status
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


SELECT
    student_id,
    first_name,
    gpa,
    fn_can_enroll(student_id, 110) AS enrollment_result
FROM students
WHERE student_id = 1016;

SELECT
    fn_letter_grade(87.3) AS grade,
    fn_letter_grade(91.2) AS grade_2,
    fn_letter_grade(55) AS grade_3
FROM dual;