
-- ===========================================
-- PHASE 1: HELPER FUNCTIONS
-- Student : Umuhoza Chanisse
-- ID      : 27769
-- ===========================================





-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a numerical score into
--           a letter grade.
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A, B, C, D, F), or
--           NULL when p_score is NULL.
-- Rules   : R6
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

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


Test the function:

SELECT fn_letter_grade(95) AS grade FROM dual;
SELECT fn_letter_grade(85) AS grade FROM dual;
SELECT fn_letter_grade(75) AS grade FROM dual;
SELECT fn_letter_grade(65) AS grade FROM dual;
SELECT fn_letter_grade(45) AS grade FROM dual;
SELECT fn_letter_grade(NULL) AS grade FROM dual;




-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (student's full name),
--           or 'Unknown student' if not found.
-- Rules   : Phase 1 - Helper Functions
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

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


Test with an existing student:

SELECT fn_student_name(1019) AS student_name
FROM dual;


Test with a nonexistent student:

SELECT fn_student_name(9999) AS student_name
FROM dual;





-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the number of available
--           seats in a course.
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (available seats), or NULL
--           if the course does not exist.
-- Rules   : R3
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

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
END fn_seats_left;
/


Test an existing course:

SELECT fn_seats_left(101) AS seats_left
FROM dual;

Test a nonexistent course:

SELECT fn_seats_left(9999) AS seats_left
FROM dual;





-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates a student's average
--           score from graded courses.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimal places,
--           or NULL if no graded courses exist.
-- Rules   : R7
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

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


Test a student with graded courses:

SELECT fn_student_average(1019) AS average_score
FROM dual;

Test a student without graded courses:

SELECT fn_student_average(1028) AS average_score
FROM dual;






-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can
--           enroll in a particular course.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 (OK or first failure reason).
-- Rules   : R1, R2, R3, R4
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_existing_count NUMBER;
    v_seats_left NUMBER;
BEGIN
    -- 1. Check whether the student exists
    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. Check whether the student is Active
    IF UPPER(NVL(v_student_status, ' ')) <> 'ACTIVE' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. Check whether the course exists
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. Check for an existing enrollment
    SELECT COUNT(*)
    INTO v_existing_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_existing_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. Check whether the course is full
    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. Check GPA for 500-level courses
    IF SUBSTR(v_course_code, -3, 1) = '5'
       AND NVL(v_student_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    -- 7. All checks passed
    RETURN 'OK';

END fn_can_enroll;
/


Test student not found:

SELECT fn_can_enroll(9999, 101) AS enrollment_check
FROM dual;
