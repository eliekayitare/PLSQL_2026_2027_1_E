-- ============================================================
-- AUCA REGISTRAR MODULE
-- INSY 8311 - ASSIGNMENT 4
-- Student: Umwali Keza Kenia
-- Student ID: 29079
--
-- PHASE 1 - HELPER FUNCTIONS
-- ============================================================


-- ===========================================
-- PHASE 1 - 1.1
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Umwali Keza Kenia | ID: 29079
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

-- ===========================================
-- TEST: fn_letter_grade with existing scores
-- Purpose: Verify letter grade conversion
--          using actual enrollment scores.
-- ===========================================

SELECT
    score,
    fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE score IS NOT NULL
FETCH FIRST 10 ROWS ONLY;

-- ===========================================
-- TEST: fn_letter_grade with NULL input
-- Purpose: Verify that the function returns
--          NULL when the input score is NULL.
-- ===========================================

SELECT fn_letter_grade(NULL) AS null_test
FROM dual;

-- ===========================================
-- PHASE 1 - 1.2
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (first and last name),
--           or 'Unknown student' if not found
-- Rules   : No data modification
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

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

-- ===========================================
-- TEST: fn_student_name with existing students
-- Purpose: Verify that the function returns
--          students' first and last names.
-- ===========================================

SELECT
    student_id,
    fn_student_name(student_id) AS student_name
FROM students
FETCH FIRST 10 ROWS ONLY;

-- ===========================================
-- TEST: fn_student_name with unknown student
-- Purpose: Verify that the function returns
--          'Unknown student' for an invalid ID.
-- ===========================================

SELECT fn_student_name(999999) AS student_name
FROM dual;

-- ===========================================
--PHASE 1 - 1.3
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (remaining seats), or NULL if course is missing
-- Rules   : Counts only Active enrollments
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students NUMBER;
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

-- ===========================================
-- TEST 1: Test fn_seats_left using existing courses
-- Purpose: Display course capacity and calculate
--          the number of remaining seats.
-- Expected: Seats left = Maximum students - Active enrollments.
-- ===========================================

SELECT
    course_code,
    course_name,
    max_students,
    fn_seats_left(course_id) AS seats_left
FROM courses
FETCH FIRST 10 ROWS ONLY;


-- ===========================================
-- TEST 2: Test fn_seats_left with an invalid course ID
-- Purpose: Verify that the function returns NULL
--          when the requested course does not exist.
-- Expected: NULL (blank result).
-- ===========================================

SELECT fn_seats_left(999999) AS seats_left
FROM dual;

-- ===========================================
--PHASE 1 - 1.4
-- FUNCTION: fn_student_average
-- Purpose : Calculates a student's average graded score
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to two decimal places,
--           or NULL if the student has no graded courses
-- Rules   : Uses only enrollments with recorded scores
-- Author  : Umwali Keza Kenia | ID: 29079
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
END;
/

-- ===========================================
-- TEST 1: Test fn_student_average for students
--          who have graded enrollments
-- Purpose: Calculate and display the average
--          score for students with recorded grades.
-- Expected: Average scores rounded to 2 decimal places.
-- ===========================================

SELECT
    student_id,
    fn_student_name(student_id) AS student_name,
    fn_student_average(student_id) AS average_score
FROM students
WHERE EXISTS (
    SELECT 1
    FROM enrollments
    WHERE enrollments.student_id = students.student_id
      AND score IS NOT NULL
)
FETCH FIRST 10 ROWS ONLY;


-- ===========================================
-- TEST 2: Test fn_student_average for students
--          without graded enrollments
-- Purpose: Verify that the function returns NULL
--          when a student has no recorded scores.
-- Expected: NULL (blank result).
-- ===========================================

SELECT
    student_id,
    fn_student_name(student_id) AS student_name,
    fn_student_average(student_id) AS average_score
FROM students
WHERE NOT EXISTS (
    SELECT 1
    FROM enrollments
    WHERE enrollments.student_id = students.student_id
      AND score IS NOT NULL
)
FETCH FIRST 10 ROWS ONLY;

-- ===========================================
--PHASE 1 - 1.5
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or the first rejection reason)
-- Rules   : R1, R2, R3 and R4
--           Checks eligibility in the required order
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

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
    -- Check 1: Student must exist
    SELECT COUNT(*)
    INTO v_student_count
    FROM students
    WHERE student_id = p_student_id;

    IF v_student_count = 0 THEN
        RETURN 'STUDENT NOT FOUND';
    END IF;

    -- Check 2: Student must be Active
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = p_student_id;

    IF v_student_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check 3: Course must exist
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

    -- Check 4: Student must not already be enrolled
    SELECT COUNT(*)
    INTO v_duplicate_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_duplicate_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check 5: Course must have available seats
    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check 6: 500-level courses require GPA >= 3.0
    IF SUBSTR(
           v_course_code,
           REGEXP_INSTR(v_course_code, '[0-9]'),
           1
       ) = '5'
       AND (v_student_gpa IS NULL OR v_student_gpa < 3.0)
    THEN
        RETURN 'GPA TOO LOW';
    END IF;

    -- All enrollment conditions passed
    RETURN 'OK';
END;
/

-- ===========================================
-- TEST 1: Test fn_can_enroll with an invalid student
-- Purpose: Verify that a missing student is rejected.
-- Expected: STUDENT NOT FOUND
-- ===========================================

SELECT fn_can_enroll(999999, 101) AS enrollment_result
FROM dual;


-- ===========================================
-- TEST 2: Test fn_can_enroll with an invalid course
-- Purpose: Verify that a missing course is rejected.
-- Expected: COURSE NOT FOUND
-- ===========================================

SELECT fn_can_enroll(1001, 999999) AS enrollment_result
FROM dual;


-- ===========================================
-- TEST 3: Test an existing student-course enrollment
-- Purpose: Verify that duplicate enrollment is rejected.
-- Expected: ALREADY ENROLLED (if an enrollment exists)
-- ===========================================

SELECT fn_can_enroll(1001, 101) AS enrollment_result
FROM dual;


-- ===========================================
-- TEST 4: Test the GPA requirement for a 500-level course
-- Purpose: Verify that students below GPA 3.0 cannot
--          enroll in a 500-level course.
-- Expected: GPA TOO LOW, if earlier checks pass.
-- ===========================================

SELECT fn_can_enroll(1010, 110) AS enrollment_result
FROM dual;