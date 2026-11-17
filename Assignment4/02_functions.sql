-- =========================================================================
-- AUCA Registrar Module 
-- Student ID: 29677
-- =========================================================================
--Phase 1: Helper functions.
--Function 1       
CREATE OR REPLACE FUNCTION fn_letter_grade
( p_score IN NUMBER )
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

--Function 2: fn_student_name.
CREATE OR REPLACE FUNCTION fn_student_name
( p_student_id IN students.student_id%TYPE )
RETURN VARCHAR2
IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
    FROM students
    WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

--Function 3: fn_seats_left.
CREATE OR REPLACE FUNCTION fn_seats_left
( p_course_id IN courses.course_id%TYPE )
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;
    SELECT COUNT(*)
    INTO v_active
    FROM enrollments
    WHERE course_id = p_course_id
    AND status = 'Active';
    RETURN v_max_students - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

--Function 4: fn_student_average.
CREATE OR REPLACE FUNCTION fn_student_average
( p_student_id IN students.student_id%TYPE )
RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score),2)
    INTO v_avg
    FROM enrollments
    WHERE student_id = p_student_id
    AND score IS NOT NULL;
   RETURN v_avg;
END;
/

--Function 5: fn_can_enroll.
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count       NUMBER;
BEGIN

    -- Check if student exists and get status/GPA
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check student status
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check if course exists and get course code
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check if already enrolled
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id
      AND status = 'Active';

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check available seats
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check GPA requirement for 500-level courses
    IF SUBSTR(v_course_code, 3, 1) = '5'
       AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';

EXCEPTION
    WHEN OTHERS THEN
        RETURN 'ERROR: ' || SQLERRM;
END fn_can_enroll;
/
