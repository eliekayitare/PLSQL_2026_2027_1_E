SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- PACKAGE : reg_util_pkg
-- Phase   : 2 - Utility Helper Functions (Assignment 5)
-- Schema  : lecturer (XEPDB1)
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
    FUNCTION is_500_level(p_course_code IN VARCHAR2) RETURN BOOLEAN;

    FUNCTION student_name(p_student_id IN students.student_id%TYPE) RETURN VARCHAR2;
    FUNCTION student_name(
        p_first_name IN students.first_name%TYPE,
        p_last_name  IN students.last_name%TYPE
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN courses.course_id%TYPE) RETURN NUMBER;
    FUNCTION seats_left(p_course_code IN courses.course_code%TYPE) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a THEN
            RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b THEN
            RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c THEN
            RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score * 2) / 2;
    END round_score;

    FUNCTION is_500_level(p_course_code IN VARCHAR2) RETURN BOOLEAN IS
        v_num_part VARCHAR2(20);
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN FALSE;
        END IF;

        v_num_part := REGEXP_SUBSTR(p_course_code, '[0-9]+');
        IF v_num_part IS NOT NULL AND TO_NUMBER(v_num_part) >= 500 AND TO_NUMBER(v_num_part) < 600 THEN
            RETURN TRUE;
        ELSE
            RETURN FALSE;
        END IF;
    END is_500_level;

    FUNCTION student_name(p_student_id IN students.student_id%TYPE) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first, v_last
        FROM students
        WHERE student_id = p_student_id;

        RETURN INITCAP(TRIM(v_first)) || ' ' || INITCAP(TRIM(v_last));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown Student (' || p_student_id || ')';
    END student_name;

    FUNCTION student_name(
        p_first_name IN students.first_name%TYPE,
        p_last_name  IN students.last_name%TYPE
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    FUNCTION seats_left(p_course_id IN courses.course_id%TYPE) RETURN NUMBER IS
        v_max_stu    courses.max_students%TYPE;
        v_active_cnt NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max_stu
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active_cnt
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_status_active;

        RETURN NVL(v_max_stu, 0) - NVL(v_active_cnt, 0);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    FUNCTION seats_left(p_course_code IN courses.course_code%TYPE) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN '0 RWF';
        END IF;
        RETURN TO_CHAR(ROUND(p_amount), 'FM999,999,999,990') || ' RWF';
    END format_rwf;
END reg_util_pkg;
/

DECLARE
    v_is_500 BOOLEAN;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade for 87.3: ' || reg_util_pkg.letter_grade(87.3));
    DBMS_OUTPUT.PUT_LINE('Rounded 87.3: ' || reg_util_pkg.round_score(87.3));

    v_is_500 := reg_util_pkg.is_500_level('CS501');

    IF v_is_500 THEN
        DBMS_OUTPUT.PUT_LINE('CS501 is a 500-level course.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('CS501 is NOT a 500-level course.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Student 1001: ' || reg_util_pkg.student_name(1001));
    DBMS_OUTPUT.PUT_LINE('Seats left (101): ' || reg_util_pkg.seats_left(101));
    DBMS_OUTPUT.PUT_LINE('Tuition sample: ' || reg_util_pkg.format_rwf(150000));
END;
/