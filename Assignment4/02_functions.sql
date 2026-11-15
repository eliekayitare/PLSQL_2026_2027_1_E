-- ===========================================
-- AUCA Registrar Module — Phase 1 Helper Functions
-- Student Name: Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

-- 1. Check if a student is active
CREATE OR REPLACE FUNCTION fn_is_student_active (
    p_student_id IN NUMBER
) RETURN BOOLEAN
IS
    v_status STUDENTS.status%TYPE;
BEGIN
    SELECT status INTO v_status
      FROM students
     WHERE student_id = p_student_id;
     
    RETURN (UPPER(v_status) = 'ACTIVE');
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN FALSE;
END fn_is_student_active;
/

-- 2. Get active enrollments count for a student
CREATE OR REPLACE FUNCTION fn_get_active_enrollments (
    p_student_id IN NUMBER
) RETURN NUMBER
IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
      INTO v_count
      FROM enrollments
     WHERE student_id = p_student_id
       AND UPPER(status) = 'ACTIVE';
       
    RETURN v_count;
END fn_get_active_enrollments;
/

-- 3. Determine if a student can enroll (Rules R1-R4)
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER
) RETURN VARCHAR2
IS
    v_student_exists NUMBER;
    v_course_exists  NUMBER;
    v_status         STUDENTS.status%TYPE;
    v_max_cap        COURSES.max_capacity%TYPE;
    v_current_enroll NUMBER;
    v_already_enrolled NUMBER;
BEGIN
    -- Verify student existence and status
    BEGIN
        SELECT status INTO v_status
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Student does not exist.';
    END;

    IF UPPER(v_status) <> 'ACTIVE' THEN
        RETURN 'Student is not active.';
    END IF;

    -- Verify course existence and capacity
    BEGIN
        SELECT max_capacity INTO v_max_cap
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Course does not exist.';
    END;

    -- Check duplicate enrollment
    SELECT COUNT(*) INTO v_already_enrolled
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id = p_course_id
       AND UPPER(status) IN ('ACTIVE', 'COMPLETED');

    IF v_already_enrolled > 0 THEN
        RETURN 'Student is already enrolled or completed this course.';
    END IF;

    -- Check course capacity limit
    SELECT COUNT(*) INTO v_current_enroll
      FROM enrollments
     WHERE course_id = p_course_id
       AND UPPER(status) = 'ACTIVE';

    IF v_current_enroll >= v_max_cap THEN
        RETURN 'Course has reached maximum capacity.';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- 4. Map numeric score to letter grade (Rule R6)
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

-- 5. Calculate student cumulative average score
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN NUMBER
) RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    SELECT AVG(score)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;
       
    RETURN v_avg;
END fn_student_average;
/



CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN COURSES.course_id%TYPE
) RETURN NUMBER 
IS
    v_max_cap   NUMBER;
    v_enrolled  NUMBER;
BEGIN
    SELECT max_students 
      INTO v_max_cap
      FROM courses 
     WHERE course_id = p_course_id;

    SELECT COUNT(*) 
      INTO v_enrolled
      FROM enrollments 
     WHERE course_id = p_course_id 
       AND UPPER(status) = 'ACTIVE';

    RETURN GREATEST(0, v_max_cap - v_enrolled);
END fn_seats_left;
/
