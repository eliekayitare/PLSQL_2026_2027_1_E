-- ===========================================
-- FILE    : 02_functions.sql
-- Purpose : Phase 1 - five helper functions (no data changes)

SET SERVEROUTPUT ON



CREATE OR REPLACE FUNCTION fn_letter_grade(p_score IN NUMBER)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    END IF;

    -- highest band first; the first match wins
    RETURN CASE
             WHEN p_score >= 90 THEN 'A'
             WHEN p_score >= 80 THEN 'B'
             WHEN p_score >= 70 THEN 'C'
             WHEN p_score >= 60 THEN 'D'
             ELSE 'F'
           END;
END fn_letter_grade;
/


CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN students.student_id%TYPE)
RETURN VARCHAR2
IS
    v_first students.first_name%TYPE;
    v_last  students.last_name%TYPE;
BEGIN
    SELECT first_name, last_name
    INTO   v_first, v_last
    FROM   students
    WHERE  student_id = p_student_id;

    RETURN v_first || ' ' || v_last;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/


CREATE OR REPLACE FUNCTION fn_seats_left(
    p_course_id IN courses.course_id%TYPE)
RETURN NUMBER
IS
    v_max   courses.max_students%TYPE;
    v_taken NUMBER;
BEGIN
    SELECT max_students INTO v_max
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*) INTO v_taken
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = 'Active';

    RETURN v_max - v_taken;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/


CREATE OR REPLACE FUNCTION fn_student_average(
    p_student_id IN students.student_id%TYPE)
RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    -- AVG ignores NULL scores; with no graded row it returns NULL
    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;

    RETURN v_avg;
END fn_student_average;
/


CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
BEGIN
    -- 1) student exists?
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2) R1: Active only
    IF NVL(v_status, '-') <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3) course exists?
    BEGIN
        SELECT course_code INTO v_code
        FROM   courses
        WHERE  course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4) R2: not already enrolled
    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5) R3: a seat must be left (reuse fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6) R4: first digit of the course number is 5 -> GPA >= 3.0
    IF REGEXP_SUBSTR(v_code, '[0-9]') = '5' AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A12
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'FUNCTION'
AND    object_name LIKE 'FN\_%' ESCAPE '\'
ORDER  BY object_name;

-- -------------------------------------------
-- Proof: every function called inside ONE SELECT on real rows
-- -------------------------------------------
COLUMN student    FORMAT A16
COLUMN letter     FORMAT A6
COLUMN can_enroll FORMAT A18
SELECT e.enrollment_id,
       fn_student_name(e.student_id)              AS student,
       c.course_code,
       e.score,
       fn_letter_grade(e.score)                   AS letter,
       fn_seats_left(c.course_id)                 AS seats_left,
       fn_student_average(e.student_id)           AS avg_score,
       fn_can_enroll(e.student_id, c.course_id)   AS can_enroll
FROM   enrollments e
JOIN   courses     c ON c.course_id = e.course_id
WHERE  e.enrollment_id <= 10
ORDER  BY e.enrollment_id;

-- Edge cases from dual: unknown IDs and the other fn_can_enroll answers
COLUMN null_grade   FORMAT A10
COLUMN unknown_name FORMAT A16
COLUMN ok_case      FORMAT A10
COLUMN gpa_case     FORMAT A12
COLUMN no_student   FORMAT A18
COLUMN no_course    FORMAT A17
SELECT fn_letter_grade(NULL)        AS null_grade,
       fn_student_name(9999)        AS unknown_name,
       fn_seats_left(999)           AS no_course_seats,
       fn_can_enroll(1010, 103)     AS ok_case,
       fn_can_enroll(1016, 110)     AS gpa_case,
       fn_can_enroll(9999, 101)     AS no_student,
       fn_can_enroll(1030, 999)     AS no_course
FROM   dual;
