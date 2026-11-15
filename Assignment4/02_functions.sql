-- =========================================================================
-- AUCA Registrar Module - Phase 1: Helper Functions (02_functions.sql)
-- Student ID: 29762 (Isano Manyovu Prince Julien)
-- =========================================================================

-- 1. Letter Grade Conversion (Rule R6)
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2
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

-- 2. Student Full Name Lookup
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN NUMBER
) RETURN VARCHAR2
IS
    v_name VARCHAR2(105);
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

-- 3. Seats Left in Course (Rule R3)
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN NUMBER
) RETURN NUMBER
IS
    v_max_cap    NUMBER;
    v_current_en NUMBER;
BEGIN
    SELECT max_students
      INTO v_max_cap
      FROM courses
     WHERE course_id = p_course_id;

    SELECT COUNT(*)
      INTO v_current_en
      FROM enrollments
     WHERE course_id = p_course_id
       AND UPPER(status) = 'ACTIVE';

    RETURN (v_max_cap - v_current_en);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- 4. Student Average Graded Score (Rule R7)
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN NUMBER
) RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;
       
    RETURN v_avg; -- Returns NULL if nothing is graded
END fn_student_average;
/

-- 5. Enrollment Eligibility Check (Rules R1 - R4)
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER
) RETURN VARCHAR2
IS
    v_status             STUDENTS.status%TYPE;
    v_student_gpa        STUDENTS.gpa%TYPE;
    v_course_code        COURSES.course_code%TYPE;
    v_already_enrolled   NUMBER;
    v_seats              NUMBER;
BEGIN
    -- Verify student existence and status (Rule R1)
    BEGIN
        SELECT status, gpa
          INTO v_status, v_student_gpa
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF UPPER(v_status) <> 'ACTIVE' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Verify course existence and get code
    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check duplicate enrollment (Rule R2)
    SELECT COUNT(*) INTO v_already_enrolled
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id = p_course_id
       AND UPPER(status) IN ('ACTIVE', 'COMPLETED');

    IF v_already_enrolled > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check course capacity limit using fn_seats_left (Rule R3)
    v_seats := fn_seats_left(p_course_id);
    IF v_seats IS NULL OR v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check 500-level course GPA requirement >= 3.0 (Rule R4)
    IF SUBSTR(v_course_code, 1, 1) = '5' AND NVL(v_student_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/