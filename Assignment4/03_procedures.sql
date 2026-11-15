-- =========================================================
-- PROCEDURE: 2.1 (pr_log_action)
-- Purpose : Inserts one row into REGISTRAR_LOG using REGISTRAR_LOG_SEQ (R8)
-- Params  : p_action IN, p_student_id IN, p_course_id IN DEFAULT NULL, p_details IN DEFAULT NULL
-- Rules   : R8
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
    COMMIT;
END pr_log_action;
/

-- =========================================================
-- PROCEDURE: 2.2 (pr_round_score)
-- Purpose : Rounds score to the nearest 0.5 using IN OUT parameter (R5)
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- Quick Test Block for Procedure 2.2
SET SERVEROUTPUT ON;
DECLARE
  v_test_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before rounding: ' || v_test_score);
  pr_round_score(v_test_score);
  DBMS_OUTPUT.PUT_LINE('After rounding: ' || v_test_score);
END;
/

-- =========================================================
-- PROCEDURE: 2.3 (pr_enroll_student)
-- Purpose : Validates enrollment via fn_can_enroll; inserts Active enrollment or logs rejection
-- Params  : p_student_id IN, p_course_id IN, p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R5, R8
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check       VARCHAR2(100);
    v_student_name VARCHAR2(100);
    v_course_code  courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    v_student_name := fn_student_name(p_student_id);
    
    BEGIN
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN v_course_code := 'UNKNOWN';
    END;

    IF v_check = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollments_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');

        pr_log_action('ENROLL', p_student_id, p_course_id, 'Successfully enrolled in course');
        
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Rejected: ' || v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
END pr_enroll_student;
/

-- =========================================================
-- PROCEDURE: 2.4 (pr_record_score)
-- Purpose : Validates/rounds score, updates enrollment score & grade via fn_letter_grade, uses SQL%ROWCOUNT
-- Params  : p_enrollment_id IN, p_score IN, p_message OUT VARCHAR2
-- Rules   : R5, R6, R8
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_score      NUMBER := p_score;
    v_grade      VARCHAR2(2);
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
BEGIN
    IF v_score < 0 OR v_score > 100 OR v_score IS NULL THEN
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id 
            FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN v_student_id := NULL; v_course_id := NULL;
        END;
        
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Invalid score value: ' || NVL(TO_CHAR(p_score), 'NULL'));
        p_message := 'Rejected: Score must be between 0 and 100.';
        RETURN;
    END IF;

    -- Round score using pr_round_score
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    -- Get old score and IDs for logging
    BEGIN
        SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score 
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: Enrollment ID does not exist.';
        RETURN;
    END;

    UPDATE enrollments
    SET score = v_score, grade = v_grade
    WHERE enrollment_id = p_enrollment_id AND status = 'Active';

    IF SQL%ROWCOUNT > 0 THEN
        pr_log_action('SCORE', v_student_id, v_course_id, 'Score updated from ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' to ' || v_score);
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    ELSE
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Enrollment not active or not found');
        p_message := 'Rejected: Enrollment is not active.';
    END IF;
END pr_record_score;
/

-- =========================================================
-- PROCEDURE: 2.5 (pr_recalculate_gpa)
-- Purpose : Recalculates GPA via fn_student_average (R7), updates students table if changed, logs 'GPA_UPDATE'
-- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules   : R7, R8
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_old_val students.gpa%TYPE;
    v_new_val students.gpa%TYPE;
    v_avg     NUMBER;
BEGIN
    -- Fetch current GPA into local variable
    SELECT gpa INTO v_old_val FROM students WHERE student_id = p_student_id;
    
    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        p_old_gpa := v_old_val;
        p_new_gpa := v_old_val;
        RETURN;
    END IF;

    -- R7: GPA calculated from average score divided by 25, max 4.00
    v_new_val := LEAST(4.00, ROUND(v_avg / 25, 2));

    IF NVL(v_old_val, -1) <> NVL(v_new_val, -1) THEN
        UPDATE students
        SET gpa = v_new_val
        WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA updated from ' || v_old_val || ' to ' || v_new_val);
    END IF;

    -- Assign to OUT parameters
    p_old_gpa := v_old_val;
    p_new_gpa := v_new_val;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/