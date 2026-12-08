-- ============================================================================
-- Assignment 4 - Phase 1: Helper Functions
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

-- 1. fn_letter_grade
/*
FUNCTION: fn_letter_grade
Purpose: converts a score to a letter grade
Params p_score IN NUMBER
Returns
VARCHAR2 (A-F), or NULL when p_score is NULL
Rules : R6
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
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

-- 2. fn_student_name
/*
FUNCTION: fn_student_name
Purpose: returns student full name or 'Unknown student' if not found
Params p_student_id IN students.student_id%TYPE
Returns
VARCHAR2
Rules : None specific (read lookup)
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_full_name VARCHAR2(200);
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

-- 3. fn_seats_left
/*
FUNCTION: fn_seats_left
Purpose: returns remaining seats for a course or NULL if course does not exist
Params p_course_id IN courses.course_id%TYPE
Returns
NUMBER
Rules : R3
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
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

-- 4. fn_student_average
/*
FUNCTION: fn_student_average
Purpose: returns average of graded scores rounded to 2 decimal places, or NULL if none
Params p_student_id IN students.student_id%TYPE
Returns
NUMBER
Rules : R7 (average component)
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;

    RETURN v_avg;
END fn_student_average;
/

-- 5. fn_can_enroll
/*
FUNCTION: fn_can_enroll
Purpose: checks whether a student can enroll in a course and returns 'OK' or first failure reason
Params p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE
Returns
VARCHAR2
Rules : R1, R2, R3, R4
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_already     NUMBER;
    v_seats_left  NUMBER;
    v_code_num    VARCHAR2(30);
    v_first_digit VARCHAR2(1);
BEGIN
    -- 1. STUDENT NOT FOUND / 2. STUDENT NOT ACTIVE (R1)
    BEGIN
        SELECT status, gpa
          INTO v_status, v_gpa
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status IS NULL OR v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. COURSE NOT FOUND
    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. ALREADY ENROLLED (R2)
    SELECT COUNT(*)
      INTO v_already
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id = p_course_id;

    IF v_already > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. COURSE FULL (R3, using fn_seats_left)
    v_seats_left := fn_seats_left(p_course_id);
    IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. GPA TOO LOW (R4: 500-level course requires GPA >= 3.0)
    v_code_num := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_code_num IS NOT NULL THEN
        v_first_digit := SUBSTR(v_code_num, 1, 1);
        IF v_first_digit = '5' AND NVL(v_gpa, 0) < 3.0 THEN
            RETURN 'GPA TOO LOW';
        END IF;
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- Verification query calling all 5 functions inside SQL
SELECT
    s.student_id,
    fn_student_name(s.student_id) AS student_name,
    fn_student_average(s.student_id) AS avg_score,
    fn_letter_grade(fn_student_average(s.student_id)) AS avg_grade,
    c.course_id,
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    fn_can_enroll(s.student_id, c.course_id) AS can_enroll_status
FROM students s
CROSS JOIN courses c
WHERE s.student_id IN (1001, 1010)
  AND c.course_id IN (101, 103)
ORDER BY s.student_id, c.course_id;