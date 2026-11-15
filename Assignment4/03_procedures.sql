-- ============================================================================
-- Script : 03_procedures.sql
-- Phase  : Phase 2 - Core Procedures (30 pts)
-- Purpose: Creates the five standalone stored procedures for the AUCA Registrar
--          Module. No COMMIT or ROLLBACK is executed inside any procedure (R9).
-- Author : [Muhire Daddy]  ID: [29637]
-- ============================================================================

SET SERVEROUTPUT ON;

-- ============================================================================
-- PROCEDURE: pr_log_action
-- Purpose  : Inserts an audit record into REGISTRAR_LOG using REGISTRAR_LOG_SEQ
-- Params   : p_action     IN registrar_log.action%TYPE,
--            p_student_id IN registrar_log.student_id%TYPE,
--            p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
--            p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules    : R8, R9
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    ) VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END pr_log_action;
/

-- ============================================================================
-- PROCEDURE: pr_round_score
-- Purpose  : Rounds a numeric score to the nearest 0.5 in place
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5, R9
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- Short test block proving pr_round_score rounds 87.3 to 87.5 (Task 2.2)
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_test_score);
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('After pr_round_score : ' || v_test_score);
END;
/

-- ============================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : Validates and enrolls a student in a course, logging the outcome
-- Params   : p_student_id IN  students.student_id%TYPE,
--            p_course_id  IN  courses.course_id%TYPE,
--            p_message    OUT VARCHAR2
-- Rules    : R1, R2, R3, R4, R8, R9 (reuses fn_can_enroll, fn_student_name,
--            pr_log_action)
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_reason      VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_reason := fn_can_enroll(p_student_id, p_course_id);

    IF v_reason = 'OK' THEN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        ) VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            'Active'
        );

        p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_course_code;
        pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
    ELSE
        p_message := 'Rejected: ' || v_reason;
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_reason);
    END IF;
END pr_enroll_student;
/

-- ============================================================================
-- PROCEDURE: pr_record_score
-- Purpose  : Validates, rounds, saves, and logs a student's course score
-- Params   : p_enrollment_id IN  enrollments.enrollment_id%TYPE,
--            p_score         IN  NUMBER,
--            p_message       OUT VARCHAR2
-- Rules    : R5, R6, R8, R9 (reuses pr_round_score, fn_letter_grade,
--            pr_log_action)
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_new_score  NUMBER;
    v_new_grade  enrollments.grade%TYPE;
BEGIN
    -- Look up existing enrollment details for logging (if found)
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_student_id := NULL;
            v_course_id  := NULL;
            v_old_score  := NULL;
    END;

    -- Validate score range 0..100 (R5)
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected, score unchanged';
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id || ': invalid score ' || NVL(TO_CHAR(p_score), 'NULL')
        );
        RETURN;
    END IF;

    -- Round score to nearest 0.5 and compute letter grade (R5, R6)
    v_new_score := p_score;
    pr_round_score(v_new_score);
    v_new_grade := fn_letter_grade(v_new_score);

    -- Update enrollment and check SQL%ROWCOUNT for non-existent enrollment_id
    UPDATE enrollments
    SET score = v_new_score,
        grade = v_new_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment ' || p_enrollment_id || ' not found'
        );
    ELSE
        p_message := 'Score saved: ' || v_new_score || ' (' || v_new_grade || ')';
        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id || ': score ' ||
            NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || v_new_score || ' (' || v_new_grade || ')'
        );
    END IF;
END pr_record_score;
/

-- ============================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : Recalculates and updates a student's GPA based on graded courses
-- Params   : p_student_id IN  students.student_id%TYPE,
--            p_old_gpa    OUT students.gpa%TYPE,
--            p_new_gpa    OUT students.gpa%TYPE
-- Rules    : R7, R8, R9 (reuses fn_student_average, pr_log_action)
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_avg_score NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    v_avg_score := fn_student_average(p_student_id);

    -- Only recalculate when student has at least one graded course (R7)
    IF v_avg_score IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg_score / 25, 2), 4.00);

    IF NVL(p_new_gpa, -1) <> NVL(p_old_gpa, -1) THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'GPA changed: ' || TO_CHAR(NVL(p_old_gpa, 0), 'FM0.00') ||
            ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
        );
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/