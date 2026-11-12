
-- =====================================================
-- PHASE 1: HELPER FUNCTIONS
-- AUCA REGISTRAR MODULE
-- Student: Umwali Keza Kenia
-- Student ID: 29079
-- =====================================================


-- =====================================================
-- 1.1 FUNCTION: fn_letter_grade
-- Purpose : Converts a score into a letter grade.
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A, B, C, D, F), or NULL
--           when p_score is NULL.
-- Rules   : R6
-- Author  : Umwali Keza Kenia | ID: 29079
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
END;
/

-- =====================================================
-- 1.2 FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (first and last name), or
--           'Unknown student' if the ID does not exist.
-- Rules   : No data modification.
-- Author  : Umwali Keza Kenia | ID: 29079
-- =====================================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_student_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- =====================================================
-- 1.3 FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course.
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (maximum students minus Active
--           enrollments), or NULL if course is missing.
-- Rules   : R3
-- Author  : Umwali Keza Kenia | ID: 29079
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
END;
/

-- =====================================================
-- 1.4 FUNCTION: fn_student_average
-- Purpose : Calculates a student's average graded score.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to two decimal places,
--           or NULL if nothing is graded.
-- Rules   : Uses only enrollments with recorded scores.
-- Author  : Umwali Keza Kenia | ID: 29079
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
END;
/

-- =====================================================
-- 1.5 FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll in
--           a particular course.
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or the first rejection reason).
-- Rules   : R1, R2, R3 and R4.
--           Checks eligibility in the required order.
-- Author  : Umwali Keza Kenia | ID: 29079
-- =====================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_count NUMBER;
    v_course_count NUMBER;

    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;

    v_duplicate_count NUMBER;
    v_seats_left NUMBER;

BEGIN
    -- Check 1: Student must exist.
    SELECT COUNT(*)
    INTO v_student_count
    FROM students
    WHERE student_id = p_student_id;

    IF v_student_count = 0 THEN
        RETURN 'STUDENT NOT FOUND';
    END IF;

    -- Check 2: Student must be Active (R1).
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = p_student_id;

    IF NVL(v_student_status, 'UNKNOWN') <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check 3: Course must exist.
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

    -- Check 4: Student must not already be enrolled (R2).
    SELECT COUNT(*)
    INTO v_duplicate_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_duplicate_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check 5: Course must have available seats (R3).
    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check 6: 500-level courses require GPA >= 3.0 (R4).
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND (v_student_gpa IS NULL OR v_student_gpa < 3.0)
    THEN
        RETURN 'GPA TOO LOW';
    END IF;

    -- All enrollment conditions passed.
    RETURN 'OK';

END;
/


-- =====================================================
-- PHASE 1: TEST ALL FIVE HELPER FUNCTIONS
-- Purpose: Verify that all five functions work inside SQL.
-- =====================================================

SELECT
    s.student_id,
    fn_student_name(s.student_id) AS student_name,
    fn_student_average(s.student_id) AS average_score,
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    fn_letter_grade(e.score) AS letter_grade,
    fn_can_enroll(s.student_id, c.course_id) AS enrollment_result

FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id

FETCH FIRST 10 ROWS ONLY;
