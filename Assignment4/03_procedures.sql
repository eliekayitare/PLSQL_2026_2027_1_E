-- ============================================================================
-- SCRIPT  : 03_procedures.sql
-- PURPOSE : Core procedures for logging, score rounding, enrollment, scoring, and GPA updates
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R1, R2, R3, R4, R5, R6, R7, R8, R9
-- ============================================================================

-- ============================================================================
-- PROCEDURE: pr_log_action
-- Purpose  : Inserts one row into REGISTRAR_LOG using REGISTRAR_LOG_SEQ
-- Params   : p_action     IN registrar_log.action%TYPE
--            p_student_id IN registrar_log.student_id%TYPE
--            p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--            p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules    : R8
-- Author   : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (
        log_id, action, student_id, course_id, details, logged_by, logged_at
    ) VALUES (
        registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details, USER, SYSDATE
    );
END pr_log_action;
/

-- ============================================================================
-- PROCEDURE: pr_round_score
-- Purpose  : Rounds the value it receives to the nearest 0.5 increment
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5
-- Author   : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- Short test block required by 2.2 for pr_round_score verification
SET SERVEROUTPUT ON;
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('Test Score 87.3 rounded result: ' || v_test_score);
END;
/

-- ============================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : Calls fn_can_enroll; inserts enrollment if 'OK', else logs rejection
-- Params   : p_student_id IN students.student_id%TYPE
--            p_course_id  IN courses.course_id%TYPE
--            p_message   OUT VARCHAR2
-- Rules    : R1, R2, R3, R4, R8, R9
-- Author   : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message   OUT VARCHAR2
) IS
    v_check        VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code  VARCHAR2(20);
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
        -- Standard insert letting date columns default or mapping without explicit enroll_date
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id, status, score, grade
        ) VALUES (
            enrollment_seq.NEXTVAL, p_student_id, p_course_id, 'Active', NULL, NULL
        );

        v_student_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;

        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
END pr_enroll_student;
/

-- ============================================================================
-- PROCEDURE: pr_record_score
-- Purpose  : Validates score range (0-100), rounds score, updates grade, uses SQL%ROWCOUNT
-- Params   : p_enrollment_id IN enrollments.enrollment_id%TYPE
--            p_score         IN NUMBER
--            p_message      OUT VARCHAR2
-- Rules    : R5, R6, R8, R9
-- Author   : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message      OUT VARCHAR2
) IS
    v_rounded_score NUMBER := p_score;
    v_grade         VARCHAR2(2);
    v_old_score     NUMBER;
    v_student_id    students.student_id%TYPE;
    v_course_id     courses.course_id%TYPE;
BEGIN
    -- Check range 0 to 100 (R5)
    IF p_score < 0 OR p_score > 100 THEN
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id
              FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN
            v_student_id := NULL; v_course_id := NULL;
        END;
        
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Invalid score: ' || p_score);
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;

    -- Retrieve old score for logging
    BEGIN
        SELECT score, student_id, course_id
          INTO v_old_score, v_student_id, v_course_id
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_old_score := NULL;
    END;

    -- Round score and get letter grade
    pr_round_score(v_rounded_score);
    v_grade := fn_letter_grade(v_rounded_score);

    -- Perform update
    UPDATE enrollments
       SET score = v_rounded_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    -- Detect missing enrollment using SQL%ROWCOUNT
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID not found: ' || p_enrollment_id);
        p_message := 'Rejected, enrollment not found';
        RETURN;
    END IF;

    -- Log successful score update
    pr_log_action(
        'SCORE', 
        v_student_id, 
        v_course_id, 
        'Old: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New: ' || v_rounded_score
    );

    p_message := 'Score saved: ' || TRIM(TO_CHAR(v_rounded_score, '990.9')) || ' (' || v_grade || ')';
END pr_record_score;
/

-- ============================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : Applies rule R7 using fn_student_average to update student GPA
-- Params   : p_student_id IN students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE
--            p_new_gpa    OUT students.gpa%TYPE
-- Rules    : R7, R8, R9
-- Author   : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_avg            NUMBER;
    v_calculated_gpa NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    v_avg := fn_student_average(p_student_id);

    -- If no graded courses, GPA remains unchanged
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    v_calculated_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);

    IF v_calculated_gpa <> p_old_gpa THEN
        UPDATE students
           SET gpa = v_calculated_gpa
         WHERE student_id = p_student_id;

        p_new_gpa := v_calculated_gpa;
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'Old: ' || p_old_gpa || ', New: ' || p_new_gpa);
    ELSE
        p_new_gpa := p_old_gpa;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/