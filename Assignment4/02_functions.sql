
-- ============================================================
-- AUCA REGISTRAR MODULE
-- PHASE 1: FUNCTIONS
-- File: 02_functions.sql
-- Author: Isaro Roxane
-- Student ID: 28762
-- ============================================================

-- ============================================================
-- FUNCTION 1: FN_LETTER_GRADE
-- Purpose: Converts a numerical score into a letter grade.
-- Parameters:
--   p_score IN NUMBER - Student's score.
-- Returns: Letter grade (A, B, C, D, F) or NULL.
-- Business Rules: R6
-- Author: Isaro Roxane
-- Student ID: 28762
-- ============================================================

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

-- ============================================================
-- FUNCTION 2: FN_STUDENT_NAME
-- Purpose: Returns the full name of a student.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
-- Returns: Student's first and last name, or Unknown student.
-- Business Rules: None
-- Author: Isaro Roxane
-- Student ID: 28762
-- ============================================================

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

-- ============================================================
-- FUNCTION 3: FN_SEATS_LEFT
-- Purpose: Calculates the number of available seats in a course.
-- Parameters:
--   p_course_id IN courses.course_id%TYPE
-- Returns: Remaining seats, or NULL if the course does not exist.
-- Business Rules: R3
-- Author: Isaro Roxane
-- Student ID: 28762
-- ============================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_seats_left NUMBER;
BEGIN
    SELECT c.max_students - COUNT(e.enrollment_id)
    INTO v_seats_left
    FROM courses c
    LEFT JOIN enrollments e
        ON c.course_id = e.course_id
        AND e.status = 'Active'
    WHERE c.course_id = p_course_id
    GROUP BY c.max_students;

    RETURN v_seats_left;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- ============================================================
-- FUNCTION 4: FN_STUDENT_AVERAGE
-- Purpose: Calculates a student's average graded score.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
-- Returns: Average score rounded to two decimal places,
--          or NULL if the student has no graded courses.
-- Business Rules: R7
-- Author: Isaro Roxane
-- Student ID: 28762
-- ============================================================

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

-- ============================================================
-- FUNCTION 5: FN_CAN_ENROLL
-- Purpose: Checks whether a student is allowed to enroll
--          in a particular course.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
--   p_course_id  IN courses.course_id%TYPE
-- Returns: 'OK' or the first enrollment rejection reason.
-- Business Rules: R1, R2, R3, R4
-- Author: Isaro Roxane
-- Student ID: 28762
-- ============================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_seats_left     NUMBER;
    v_count          NUMBER;
BEGIN

    -- Check whether the student exists.
    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- R1: Only Active students can enroll.
    IF UPPER(v_student_status) <> 'ACTIVE' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether the course exists.
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- R2: A student cannot enroll in the same course twice.
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- R3: Check whether the course has available seats.
    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- R4: 500-level courses require GPA of at least 3.0.
    IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = '5'
       AND NVL(v_student_gpa, 0) < 3.0
    THEN
        RETURN 'GPA TOO LOW';
    END IF;

    -- Student meets all enrollment requirements.
    RETURN 'OK';

END;
/

-- ============================================================
-- PHASE 1 TESTS
-- Run the following queries after compiling the functions.
-- ============================================================


-- ============================================================
-- TEST 1: FN_LETTER_GRADE
-- Expected: 92.5 gives grade A.
-- ============================================================

SELECT
    92.5 AS SCORE,
    fn_letter_grade(92.5) AS LETTER_GRADE
FROM dual;


-- ============================================================
-- TEST 2: FN_STUDENT_NAME
-- Expected: Alice Johnson.
-- ============================================================

SELECT
    1001 AS STUDENT_ID,
    fn_student_name(1001) AS STUDENT_NAME
FROM dual;


-- ============================================================
-- TEST 3: FN_SEATS_LEFT
-- Expected: Remaining seats for all courses.
-- ============================================================

SELECT
    COURSE_ID,
    COURSE_CODE,
    COURSE_NAME,
    MAX_STUDENTS,
    fn_seats_left(COURSE_ID) AS SEATS_LEFT
FROM COURSES
ORDER BY COURSE_ID;


-- ============================================================
-- TEST 4: FN_STUDENT_AVERAGE
-- Expected: Student 1001 average = 88.5.
-- ============================================================

SELECT
    1001 AS STUDENT_ID,
    fn_student_average(1001) AS STUDENT_AVERAGE
FROM dual;


-- ============================================================
-- TEST 5: FN_CAN_ENROLL
-- Expected: ALREADY ENROLLED.
-- ============================================================

SELECT
    1001 AS STUDENT_ID,
    101 AS COURSE_ID,
    fn_can_enroll(1001, 101) AS ENROLLMENT_RESULT
FROM dual;


-- ============================================================
-- TEST 6: FN_CAN_ENROLL VALIDATION
-- Tests different enrollment situations.
-- ============================================================

SELECT 'T1' AS TEST,
       fn_can_enroll(1010, 103) AS RESULT
FROM dual

UNION ALL

SELECT 'T2',
       fn_can_enroll(1001, 101)
FROM dual

UNION ALL

SELECT 'T3',
       fn_can_enroll(1016, 110)
FROM dual

UNION ALL

SELECT 'T4',
       fn_can_enroll(9999, 101)
FROM dual

UNION ALL

SELECT 'T5',
       fn_can_enroll(1030, 999)
FROM dual;


-- ============================================================
-- FINAL CHECK: CONFIRM ALL FIVE FUNCTIONS ARE VALID
-- Expected: Five rows, all with VALID status.
-- ============================================================

SELECT
    OBJECT_NAME,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'FUNCTION'
AND OBJECT_NAME IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL'
)
ORDER BY OBJECT_NAME;

-- ============================================================
-- END OF PHASE 1
-- ============================================================
