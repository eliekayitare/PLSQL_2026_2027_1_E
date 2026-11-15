-- ============================================================================
-- SCRIPT  : 03_procedures.sql
-- Purpose : PHASE 2 - Core procedures
-- Author  : Hirwa Joshua | ID: 28324
-- Depends : 01 (registrar_log, registrar_log_seq), 02 (functions)
-- Contains: pr_log_action, pr_enroll_student, pr_record_score, pr_recalculate_gpa
-- ============================================================================

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts an audit trail entry into registrar_log
-- Params  : p_action IN, p_student_id IN, p_course_id IN, p_details IN
-- Rules   : R9
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE,
    p_details    IN registrar_log.details%TYPE
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls an eligible student in a course and logs the outcome
-- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R5, R9
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check        VARCHAR2(100);
    v_student_name VARCHAR2(100);
    v_course_code  courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_check = 'OK' THEN
        v_student_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Reason: ' || v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records a student's score in a course and logs the outcome
-- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
-- Rules   : R6, R9
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_sid NUMBER; v_cid NUMBER;
BEGIN
    BEGIN
        SELECT student_id, course_id INTO v_sid, v_cid
          FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment '||p_enrollment_id||' not found');
        p_message := 'Rejected, enrollment not found';
        RETURN;
    END;
IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_sid, v_cid, 'Invalid score: '||p_score);
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;
    UPDATE enrollments SET score = p_score WHERE enrollment_id = p_enrollment_id;
    pr_log_action('SCORE', v_sid, v_cid,
                  'Score '||p_score||' ('||fn_letter_grade(p_score)||')');
    p_message := 'Score saved: '||p_score||' ('||fn_letter_grade(p_score)||')';
END;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates and updates a student's GPA if changed
-- Params  : p_student_id IN NUMBER, p_old OUT NUMBER, p_new OUT NUMBER
-- Rules   : R7, R9
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old        OUT NUMBER,
    p_new        OUT NUMBER
) IS
BEGIN
    SELECT gpa INTO p_old FROM students WHERE student_id = p_student_id;
    p_new := fn_gpa(p_student_id);
    IF p_new IS NOT NULL AND NVL(p_old,-1) <> p_new THEN
        UPDATE students SET gpa = p_new WHERE student_id = p_student_id;
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA '||p_old||' -> '||p_new);
    END IF;
END;
/
