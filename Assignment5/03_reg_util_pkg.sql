-- ============================================================================
-- File: 03_reg_util_pkg.sql
-- Phase 2: reg_util_pkg (shared functions and overloading)
-- Author: Daddy Muhire | ID: 29637
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS
/*
PACKAGE: reg_util_pkg
Purpose: Shared pure utility functions and overloaded lookups for registration and reporting
Public:  letter_grade, round_score, student_name (2 versions),
         seats_left (2 versions), format_rwf
Author:  Daddy Muhire | ID: 29637
*/

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    /*
    FUNCTION: letter_grade
    Parameters: p_score IN NUMBER
    Rules: R6 (90+ A, 80-<90 B, 70-<80 C, 60-<70 D, <60 F; NULL -> NULL)
    */
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN CASE
            WHEN p_score >= reg_constants_pkg.c_min_grade_a THEN 'A'
            WHEN p_score >= reg_constants_pkg.c_min_grade_b THEN 'B'
            WHEN p_score >= reg_constants_pkg.c_min_grade_c THEN 'C'
            WHEN p_score >= reg_constants_pkg.c_min_grade_d THEN 'D'
            ELSE 'F'
        END;
    END letter_grade;

    /*
    FUNCTION: round_score
    Parameters: p_score IN NUMBER
    Rules: R5 (round score to nearest 0.5 step; NULL -> NULL)
    */
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    END round_score;

    /*
    FUNCTION: student_name (overload 1: by student_id)
    Parameters: p_student_id IN NUMBER
    Rules: Returns full name or 'Unknown student'
    */
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        SELECT first_name, last_name
          INTO v_first_name, v_last_name
          FROM students
         WHERE student_id = p_student_id;

        RETURN student_name(v_first_name, v_last_name);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    /*
    FUNCTION: student_name (overload 2: by first and last name)
    Parameters: p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    Rules: Trimmed and in proper case
    */
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        v_full VARCHAR2(200);
    BEGIN
        v_full := TRIM(INITCAP(NVL(TRIM(p_first_name), '')) || ' ' || INITCAP(NVL(TRIM(p_last_name), '')));
        IF v_full IS NULL THEN
            RETURN 'Unknown student';
        END IF;
        RETURN v_full;
    END student_name;

    /*
    FUNCTION: seats_left (overload 1: by course_id)
    Parameters: p_course_id IN NUMBER
    Rules: R1, R3 (max_capacity - Active enrollments; NULL if course not found)
    */
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_capacity NUMBER;
        v_active_cnt   NUMBER;
    BEGIN
        IF p_course_id IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT max_capacity
          INTO v_max_capacity
          FROM courses
         WHERE course_id = p_course_id;

        SELECT COUNT(*)
          INTO v_active_cnt
          FROM enrollments
         WHERE course_id = p_course_id
           AND status = reg_constants_pkg.c_status_active;

        RETURN v_max_capacity - v_active_cnt;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    /*
    FUNCTION: seats_left (overload 2: by course_code)
    Parameters: p_course_code IN VARCHAR2
    Rules: R1, R3 (resolves course_id and delegates to seats_left(NUMBER))
    */
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT course_id
          INTO v_course_id
          FROM courses
         WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    /*
    FUNCTION: format_rwf
    Parameters: p_amount IN NUMBER
    Rules: R10 (formats amount as 'RWF 1,500,000')
    */
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN 'RWF 0';
        END IF;

        RETURN 'RWF ' || TRIM(TO_CHAR(ROUND(p_amount), '999,999,999,999'));
    END format_rwf;

END reg_util_pkg;
/

-- Proof query: all functions usable inside a single SELECT on real rows
SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id) AS student_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS student_by_parts,
       c.course_code,
       reg_util_pkg.round_score(e.score) AS rounded_score,
       reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS calc_grade,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000) AS course_tuition
  FROM enrollments e
  JOIN students s
    ON s.student_id = e.student_id
  JOIN courses c
    ON c.course_id = e.course_id
 WHERE ROWNUM <= 5;