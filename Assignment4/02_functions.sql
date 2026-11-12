
-- ===========================================
-- Manzi Kevin | ID: 28242
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6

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
END;
/


-- function: retrieve student full name
-- fn_student_name

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_name VARCHAR2(101);
BEGIN
    SELECT NVL(MAX(first_name || ' ' || last_name), 'Unknown student')
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;
    RETURN v_student_name;
END;
/


-- function: calculate remaining seats in a course
-- fn_seats_left
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_seats_left NUMBER;
BEGIN
    SELECT
        (SELECT max_students
         FROM courses
         WHERE course_id = p_course_id)
        -
        (SELECT COUNT(*)
         FROM enrollments
         WHERE course_id = p_course_id
         AND status = 'Active')
    INTO v_seats_left
    FROM dual;

    RETURN v_seats_left;
END;
/
-- function: calculate student average score
-- fn_student_average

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

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll
-- Params  : p_student_id IN, p_course_id IN
-- Returns : VARCHAR2 (OK or rejection reason)
-- Rules   : R1, R2, R3, R4
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_seats NUMBER;
    v_count NUMBER;
BEGIN
    SELECT status, gpa
    INTO v_status, v_gpa
    FROM students
    WHERE student_id = p_student_id;

    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    v_seats := fn_seats_left(p_course_id);

    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        SELECT COUNT(*)
        INTO v_count
        FROM students
        WHERE student_id = p_student_id;

        IF v_count = 0 THEN
            RETURN 'STUDENT NOT FOUND';
        ELSE
            RETURN 'COURSE NOT FOUND';
        END IF;
END;
/
-- SELECT statement that calls each function at least once

SELECT
    s.student_id,
    c.course_id,
    e.score,
    fn_letter_grade(e.score) AS letter_grade,
    fn_student_name(s.student_id) AS student_name,
    fn_seats_left(c.course_id) AS seats_left,
    fn_student_average(s.student_id) AS student_average,
    fn_can_enroll(s.student_id, c.course_id) AS enrollment_status
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE ROWNUM = 1;
