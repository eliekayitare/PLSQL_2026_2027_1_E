SET SERVEROUTPUT ON;

-- =========================================================
-- FUNCTION 1: fn_letter_grade
-- Purpose : Converts a numerical score into a letter grade.
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A, B, C, D, F), NULL if score is NULL.
-- Rules   : R6
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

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

-- =========================================================
-- FUNCTION 2: fn_student_name
-- Purpose : Returns a student's full name using student ID.
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
-- Returns : VARCHAR2 (full name), or 'Unknown student'
--           if the student does not exist.
-- Rules   : None (helper function)
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;
    RETURN v_student_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';

    WHEN OTHERS THEN
        RETURN 'Unknown student';

END;
/

-- =========================================================
-- FUNCTION 3: fn_seats_left
-- Purpose : Calculates the remaining seats in a course.
-- Params  : p_course_id IN COURSES.COURSE_ID%TYPE
-- Returns : NUMBER (remaining seats), NULL if course
--           does not exist.
-- Rules   : R3
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
    v_active_count NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = p_course_id
    AND status = 'Active';

    RETURN v_max_students - v_active_count;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;

END;
/

-- =========================================================
-- FUNCTION 4: fn_student_average
-- Purpose : Calculates the average of a student's graded
--           course scores.
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
-- Returns : NUMBER (average rounded to 2 decimal places),
--           NULL if no graded courses exist.
-- Rules   : R7 (average calculation only; not GPA update)
-- Author  : Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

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

-- =========================================================
-- FUNCTION 5: fn_can_enroll
-- Purpose : Checks whether a student is allowed to enroll
--           in a particular course.
--
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
--           p_course_id  IN COURSES.COURSE_ID%TYPE
--
-- Returns : VARCHAR2
--           'OK' when enrollment is allowed.
--           Otherwise, returns the first failed rule.
--
-- Rules   : R1, R2, R3, R4
--           Uses fn_seats_left for R3.
--
-- Author  : Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_enrollment_count NUMBER;
    v_seats_left NUMBER;
BEGIN

    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_student_status <> 'Active'
       OR v_student_status IS NULL THEN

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
    INTO v_enrollment_count
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

    IF v_enrollment_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    IF SUBSTR(v_course_code, 1, 1) = '5'
       AND NVL(v_student_gpa, 0) < 3.0 THEN

        RETURN 'GPA TOO LOW';

    END IF;

    RETURN 'OK';

EXCEPTION
    WHEN OTHERS THEN
        RETURN 'ERROR: ' || SQLERRM;

END;
/


SELECT
    s.student_id,

    fn_letter_grade(
        (
            SELECT MAX(e.score)
            FROM enrollments e
            WHERE e.student_id = s.student_id
            AND e.score IS NOT NULL
        )
    ) AS letter_grade,

    fn_student_name(s.student_id) AS student_name,

    fn_seats_left(
        (
            SELECT MIN(c.course_id)
            FROM courses c
        )
    ) AS seats_left,

    fn_student_average(s.student_id) AS student_average,

    fn_can_enroll(
        s.student_id,
        (
            SELECT MIN(c.course_id)
            FROM courses c
        )
    ) AS enrollment_check

FROM students s
WHERE ROWNUM <= 10
ORDER BY s.student_id;




