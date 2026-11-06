-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 : The AUCA Registrar Module
-- Script      : 03_procedures.sql  (Phase 2)
-- Author      : Keza Uluat Kendra | ID: 29083
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE    DEFAULT NULL
-- Rules   : R8, R9
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id,
                               details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT enrollments.score%TYPE
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course after checking all rules
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1, R2, R3, R4 (via fn_can_enroll), R8, R9
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result      VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                 enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                TRUNC(SYSDATE), 'Active');

        SELECT course_code
        INTO   v_course_code
        FROM   courses
        WHERE  course_id = p_course_id;

        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                     || ' in ' || v_course_code;

        pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
        p_message := 'Rejected: ALREADY ENROLLED';
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
-- Rules   : R5 (via pr_round_score), R6 (via fn_letter_grade), R8, R9
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  enrollments.score%TYPE,
    p_message       OUT VARCHAR2
)
IS
    v_score      enrollments.score%TYPE := p_score;
    v_old_score  enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
BEGIN
    BEGIN
        SELECT score, student_id, course_id
        INTO   v_old_score, v_student_id, v_course_id
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_old_score  := NULL;
            v_student_id := NULL;
            v_course_id  := NULL;
    END;

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ': score '
                      || NVL(TO_CHAR(p_score), 'NULL') || ' outside 0-100');
        p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                     || ' is outside 0-100, score unchanged';
        RETURN;
    END IF;

    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ': old score '
                      || NVL(TO_CHAR(v_old_score), 'NULL')
                      || ', new score ' || TO_CHAR(v_score) || ' (' || v_grade || ')');
        p_message := 'Score saved: ' || TO_CHAR(v_score) || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates and stores a student's GPA
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7 (via fn_student_average), R8, R9
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_avg NUMBER;
BEGIN
    SELECT gpa
    INTO   p_old_gpa
    FROM   students
    WHERE  student_id = p_student_id;

    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4);

    IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
        UPDATE students
        SET    gpa = p_new_gpa
        WHERE  student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                      || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/

-- ---------------------------------------------------------------------
-- Phase 2 tests (rolled back so the data stays unchanged)
-- ---------------------------------------------------------------------
DECLARE
    v_score enrollments.score%TYPE := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- pr_round_score ---');
    DBMS_OUTPUT.PUT_LINE('Before call: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After call : ' || v_score);
END;
/

DECLARE
    v_msg  VARCHAR2(200);
    v_old  students.gpa%TYPE;
    v_new  students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- pr_enroll_student ---');
    pr_enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_enroll_student(p_student_id => 9999, p_course_id => 101, p_message => v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    DBMS_OUTPUT.PUT_LINE('--- pr_record_score ---');
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    DBMS_OUTPUT.PUT_LINE('--- pr_recalculate_gpa ---');
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Student 1001: ' || TO_CHAR(v_old, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END;
/

SELECT log_id, action, student_id, course_id, details, logged_by, logged_at
FROM   registrar_log
ORDER BY log_id;

ROLLBACK;
