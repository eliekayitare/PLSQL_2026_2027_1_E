-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a numerical score into
--           a letter grade.
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL
-- Rules   : R6
-- Names  : Nelia Pius Okumu
-- ID     : 28215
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

-- Testing
SELECT
    fn_letter_grade(95) AS grade_a,
    fn_letter_grade(85) AS grade_b,
    fn_letter_grade(75) AS grade_c,
    fn_letter_grade(65) AS grade_d,
    fn_letter_grade(45) AS grade_f
FROM dual;

SELECT fn_letter_grade(NULL) AS grade_result
FROM dual;

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2, or 'Unknown student'
-- Rules   : None
-- Names  : Nelia Pius Okumu
-- ID     : 28215
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/

--Testing
SELECT fn_student_name(1001) AS student_name
FROM dual;

SELECT fn_student_name(9999) AS student_name
FROM dual;

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates available seats in a course.
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER, or NULL if course does not exist
-- Rules   : R3
-- Names  : Nelia Pius Okumu
-- ID     : 28215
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

--Testing
SELECT course_code, fn_seats_left(course_id) AS seats_left
FROM courses;

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates the average of graded scores.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimal places,
--           or NULL if nothing is graded.
-- Rules   : R7
-- Names  : Nelia Pius Okumu
-- ID     : 28215 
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

--Testing
SELECT student_id,
       fn_student_average(student_id) AS average_score
FROM students;

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll
--           in a course.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or rejection reason)
-- Rules   : R1, R2, R3, R4
-- Names  : Nelia Pius Okumu
-- ID     : 28215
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
    v_count NUMBER;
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

    -- Check whether student is active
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

    -- Check duplicate enrollment
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check available seats
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check GPA requirement for 500-level courses
    IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- Testing
SELECT
    fn_can_enroll(1010, 103) AS enrollment_check
FROM dual;

-- ===========================================
-- TESTING ALL FIVE FUNCTIONS
-- ===========================================

SELECT
    fn_letter_grade(e.score) AS letter_grade,
    fn_student_name(s.student_id) AS student_name,
    fn_seats_left(c.course_id) AS seats_left,
    fn_student_average(s.student_id) AS average_score,
    fn_can_enroll(s.student_id, c.course_id) AS enrollment_check
FROM students s
CROSS JOIN courses c
JOIN enrollments e
    ON e.student_id = s.student_id
   AND e.course_id = c.course_id
WHERE ROWNUM = 1;