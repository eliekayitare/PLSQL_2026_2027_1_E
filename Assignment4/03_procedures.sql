-- AUCA INSY 8311 - Assignment 4
-- PHASE 2: core procedures
SET SERVEROUTPUT ON
SET DEFINE OFF

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts an audit event
-- Params  : p_action IN, p_student_id IN,
--           p_course_id IN DEFAULT NULL, p_details IN DEFAULT NULL
-- Rules   : R8
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log
      (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES
      (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
       p_details, USER, SYSDATE);
END;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds score to nearest half point
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score = ' || v_score);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student after eligibility checks
-- Params  : p_student_id IN, p_course_id IN, p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R8, R9
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_reason VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
    v_enrollment_id enrollments.enrollment_id%TYPE;
BEGIN
    v_reason := fn_can_enroll(p_student_id, p_course_id);

    IF v_reason = 'OK' THEN
        SELECT course_code INTO v_course_code
          FROM courses WHERE course_id = p_course_id;

        v_enrollment_id := enrollment_seq.NEXTVAL;
        INSERT INTO enrollments
          (enrollment_id, student_id, course_id, enrollment_date, status, score, grade)
        VALUES
          (v_enrollment_id, p_student_id, p_course_id, SYSDATE, 'Active', NULL, NULL);

        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrollment ID: ' || v_enrollment_id);
        p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_reason);
        p_message := 'Rejected: ' || v_reason;
    END IF;
END;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Validates and records an enrollment score
-- Params  : p_enrollment_id IN, p_score IN, p_message OUT VARCHAR2
-- Rules   : R5, R6, R8, R9
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_score NUMBER := p_score;
    v_old_score enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id
              FROM enrollments WHERE enrollment_id = p_enrollment_id;
            pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                          'Invalid score: ' || p_score);
        EXCEPTION WHEN NO_DATA_FOUND THEN
            pr_log_action('SCORE_REJECTED', NULL, NULL,
                          'Enrollment not found: ' || p_enrollment_id);
        END;
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    BEGIN
        SELECT score, student_id, course_id
          INTO v_old_score, v_student_id, v_course_id
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment not found: ' || p_enrollment_id);
        p_message := 'Rejected: enrollment not found';
        RETURN;
    END;

    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
       SET score = v_score, grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment not found: ' || p_enrollment_id);
        p_message := 'Rejected: enrollment not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                      '; New score: ' || v_score);
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
END;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates and stores one student's GPA
-- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules   : R7, R8, R9
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
    v_current_gpa students.gpa%TYPE;
BEGIN
    SELECT gpa INTO v_current_gpa
      FROM students WHERE student_id = p_student_id;

    p_old_gpa := v_current_gpa;
    p_new_gpa := v_current_gpa;

    v_average := fn_student_average(p_student_id);

    IF v_average IS NOT NULL THEN
        p_new_gpa := ROUND(LEAST(4, v_average / 25), 2);

        IF NVL(p_new_gpa, -1) <> NVL(p_old_gpa, -1) THEN
            UPDATE students SET gpa = p_new_gpa
             WHERE student_id = p_student_id;

            pr_log_action('GPA_UPDATE', p_student_id, NULL,
                          'Old GPA: ' || p_old_gpa || '; New GPA: ' || p_new_gpa);
        END IF;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END;
/
