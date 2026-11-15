
-- PHASE 1: helper functions
SET SERVEROUTPUT ON;

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2   , or NULL when p_score is NULL
-- Rules   : R6
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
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
END;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's first and last name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2; 'Unknown student' if absent
-- Rules   : Supporting helper
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
    v_name VARCHAR2(200);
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

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : returns capacity minus Active enrollments
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER; NULL if course does not exist
-- Rules   : R3
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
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
END;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals; NULL if no graded courses
-- Rules   : supports R7
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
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
-- Purpose : returns 'OK' or the first enrollment rule that fails
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 status/reason
-- Rules   : R1, R2, R3, R4
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa
          INTO v_status, v_gpa
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> 'Active' OR v_status IS NULL THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*)
      INTO v_count
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;
    
        IF REGEXP_LIKE(TRIM(v_course_code), '^CS5')
   AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
END IF;

    RETURN 'OK';
END;
/

-- Function smoke tests: run after creating all five functions.
SELECT course_code, fn_seats_left(course_id) AS seats_left
FROM courses;

SELECT student_id, fn_student_name(student_id) AS student_name,
       fn_student_average(student_id) AS average_score
FROM students
WHERE ROWNUM <= 10;

SELECT score, fn_letter_grade(score) AS letter_grade
FROM (
    SELECT score FROM enrollments WHERE score IS NOT NULL AND ROWNUM <= 10
);

SELECT s.student_id, c.course_id,
       fn_can_enroll(s.student_id, c.course_id) AS enrollment_check
FROM students s CROSS JOIN courses c
WHERE ROWNUM <= 10;
