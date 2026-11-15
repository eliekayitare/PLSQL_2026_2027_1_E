
-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL for NULL score
-- Rules   : R6
-- ID: 28036
-- Names  : Ghislaine Isimbi Kabera 
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade(
    p_score IN NUMBER
)
RETURN VARCHAR2
IS
    v_grade VARCHAR2(1);
BEGIN
    IF p_score IS NULL THEN
        v_grade := NULL;
    ELSIF p_score >= 90 THEN
        v_grade := 'A';
    ELSIF p_score >= 80 THEN
        v_grade := 'B';
    ELSIF p_score >= 70 THEN
        v_grade := 'C';
    ELSIF p_score >= 60 THEN
        v_grade := 'D';
    ELSE
        v_grade := 'F';
    END IF;

    RETURN v_grade;
END fn_letter_grade;
/


-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the student's full name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (full name or Unknown student)
-- Rules   : None directly
-- Names : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
BEGIN
    SELECT first_name, last_name
    INTO v_first_name, v_last_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_first_name || ' ' || v_last_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/


-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates available seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (seats left or NULL)
-- Rules   : R3
-- Names : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left(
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


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates average graded score
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (average score or NULL)
-- Rules   : R7
-- Names : Ghislaine Isimbi Kabera | ID: 28036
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
END fn_student_average;
/
