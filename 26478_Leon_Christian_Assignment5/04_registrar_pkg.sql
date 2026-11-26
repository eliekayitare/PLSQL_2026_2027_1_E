-- ============================================================================
-- PHASE 3: registrar_pkg - Private Routines, Session State & Initialization
-- Student: Leon Christian | ID: 26478
-- Assignment 5: Registrar Module 2.0 – Packages
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE SPECIFICATION: registrar_pkg
-- Purpose: Enrollment, scores and GPA management (R1-R9).
-- Public : enroll_student(2 versions), record_score, 
--          recalculate_gpa, print_session_summary, reset_session
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg IS
    -- Enroll by course ID
    PROCEDURE enroll_student(
        p_student_id IN NUMBER, 
        p_course_id  IN NUMBER, 
        p_message    OUT VARCHAR2);
    
    -- Enroll by course code (overloaded)
    PROCEDURE enroll_student(
        p_student_id IN NUMBER, 
        p_course_code IN VARCHAR2, 
        p_message     OUT VARCHAR2);
    
    -- Record a score
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER, 
        p_score         IN NUMBER, 
        p_message       OUT VARCHAR2);
    
    -- Recalculate GPA
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER, 
        p_old_gpa    OUT NUMBER, 
        p_new_gpa    OUT NUMBER);
    
    -- Print session counters
    PROCEDURE print_session_summary;
    
    -- Reset session counters
    PROCEDURE reset_session;
END registrar_pkg;
/

-- ===========================================
-- PACKAGE BODY: registrar_pkg
-- Implements public procedures + private routines + session state + init section
-- ===========================================
CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- ===========================================
    -- PRIVATE SESSION STATE VARIABLES
    -- Persist for the duration of the database session.
    -- Updated by every public procedure call.
    -- ===========================================
    v_session_start TIMESTAMP;
    v_current_semester VARCHAR2(20);
    v_count_enrolled   NUMBER := 0;
    v_count_rejected   NUMBER := 0;
    v_count_scores_ok  NUMBER := 0;
    v_count_scores_rej NUMBER := 0;
    v_count_gpa_upd    NUMBER := 0;

    -- ===========================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose: Validates enrollment eligibility per R1-R4.
    -- Returns: 'OK' or first failing rule message.
    -- Note   : Uses reg_util_pkg.seats_left and reg_constants_pkg constants.
    -- ===========================================
    FUNCTION can_enroll(
        p_student_id IN NUMBER, 
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_exists      NUMBER;
        v_seats       NUMBER;
        v_course_num  NUMBER := 0;
    BEGIN
        -- Check student exists and is Active (R1)
        BEGIN
            SELECT status, gpa INTO v_status, v_gpa
            FROM students WHERE student_id = p_student_id;
            
            IF v_status != reg_constants_pkg.c_status_active THEN
                RETURN 'STUDENT NOT ACTIVE';
            END IF;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;
        
        -- Check course exists and extract level (R4)
        BEGIN
            SELECT TO_NUMBER(SUBSTR(course_code, 3)) INTO v_course_num
            FROM courses WHERE course_id = p_course_id;
        EXCEPTION
            WHEN OTHERS THEN 
                RETURN 'COURSE NOT FOUND';
        END;
        
        -- Check already enrolled (R2)
        SELECT COUNT(*) INTO v_exists
        FROM enrollments 
        WHERE student_id = p_student_id AND course_id = p_course_id;
        
        IF v_exists > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;
        
        -- Check seats available (R3)
        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;
        
        -- Check GPA for 500-level courses (R4)
        IF v_course_num >= 500 AND v_gpa < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;
        
        RETURN 'OK';
    END can_enroll;

    -- ===========================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose: Inserts one row into REGISTRAR_LOG using sequence (R8).
    -- Called by all public procedures that modify data.
    -- ===========================================
    PROCEDURE log_action(
        p_action    IN registrar_log.action%TYPE,
        p_student_id IN registrar_log.student_id%TYPE DEFAULT NULL,
        p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
        p_details    IN registrar_log.details%TYPE DEFAULT NULL
    ) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details, USER, SYSDATE);
    END log_action;

    -- ===========================================
    -- PRIVATE FUNCTION: student_average
    -- Purpose: Calculates the average of a student's graded enrollments.
    -- ===========================================
    FUNCTION student_average(
        p_student_id IN students.student_id%TYPE
    ) RETURN NUMBER IS
        v_average NUMBER;
    BEGIN
        SELECT ROUND(AVG(score), 2) INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id AND score IS NOT NULL;

        RETURN v_average;
    END student_average;

    -- ===========================================
    -- PUBLIC PROCEDURE: enroll_student (Version 1 - by ID)
    -- Purpose: Validates and processes enrollment. Updates session counter.
    -- Rules  : R1, R2, R3, R4, R8, R9
    -- ===========================================
    PROCEDURE enroll_student(
        p_student_id IN NUMBER, 
        p_course_id  IN NUMBER, 
        p_message    OUT VARCHAR2
    ) IS
        v_check_result VARCHAR2(50);
        v_student_name VARCHAR2(61);
        v_course_code  courses.course_code%TYPE;
    BEGIN
        v_check_result := can_enroll(p_student_id, p_course_id);
        
        IF v_check_result = 'OK' THEN
            v_student_name := reg_util_pkg.student_name(p_student_id);
            SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
            
            INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_status_active);
            
            log_action(reg_constants_pkg.c_action_enroll, p_student_id, p_course_id, 
                       'Enrolled via registrar module');
            
            p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code || ' (' || v_current_semester || ')';
            v_count_enrolled := v_count_enrolled + 1;
        ELSE
            log_action(reg_constants_pkg.c_action_enroll_rej, p_student_id, p_course_id, 
                       'Reason: ' || v_check_result);
            
            p_message := 'Rejected: ' || v_check_result;
            v_count_rejected := v_count_rejected + 1;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error during enrollment: ' || SQLERRM;
    END enroll_student;

    -- ===========================================
    -- PUBLIC PROCEDURE: enroll_student (Version 2 - by code)
    -- Purpose: Finds course_id then delegates to Version 1.
    -- DESIGN: Ensures enrollment logic exists only once.
    -- ===========================================
    PROCEDURE enroll_student(
        p_student_id IN NUMBER, 
        p_course_code IN VARCHAR2, 
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id INTO v_course_id 
            FROM courses WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: COURSE NOT FOUND';
                v_count_rejected := v_count_rejected + 1;
                log_action(reg_constants_pkg.c_action_enroll_rej, p_student_id, NULL, 
                           'Course code not found: ' || p_course_code);
                RETURN;
        END;
        
        -- Delegate to Version 1
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- ===========================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose: Validates, rounds, and records score. Updates session counter.
    -- Rules  : R5, R6, R8, R9
    -- ===========================================
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER, 
        p_score         IN NUMBER, 
        p_message       OUT VARCHAR2
    ) IS
        v_old_score    enrollments.score%TYPE;
        v_new_score    NUMBER;
        v_letter_grade VARCHAR2(2);
        v_rows_updated NUMBER;
    BEGIN
        -- Validate score range (R5)
        IF p_score < reg_constants_pkg.c_score_min OR p_score > reg_constants_pkg.c_score_max THEN
            log_action(reg_constants_pkg.c_action_score_rej, NULL, NULL, 
                       'Invalid score ' || p_score || ' for enrollment ' || p_enrollment_id);
            p_message := 'Rejected: Score must be between ' || reg_constants_pkg.c_score_min || ' and ' || reg_constants_pkg.c_score_max;
            v_count_scores_rej := v_count_scores_rej + 1;
            RETURN;
        END IF;
        
        -- Get old score for logging
        BEGIN
            SELECT score INTO v_old_score 
            FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_action_score_rej, NULL, NULL, 
                           'Enrollment ' || p_enrollment_id || ' not found');
                p_message := 'Rejected: Enrollment not found';
                v_count_scores_rej := v_count_scores_rej + 1;
                RETURN;
        END;
        
        -- Round score (R5) and calculate grade (R6)
        v_new_score := reg_util_pkg.round_score(p_score);
        v_letter_grade := reg_util_pkg.letter_grade(v_new_score);
        
        -- Update enrollment
        UPDATE enrollments 
        SET score = v_new_score, grade = v_letter_grade
        WHERE enrollment_id = p_enrollment_id;
        
        v_rows_updated := SQL%ROWCOUNT;
        
        IF v_rows_updated = 0 THEN
            log_action(reg_constants_pkg.c_action_score_rej, NULL, NULL, 
                       'Update failed for enrollment ' || p_enrollment_id);
            p_message := 'Rejected: Update failed';
            v_count_scores_rej := v_count_scores_rej + 1;
        ELSE
            log_action(reg_constants_pkg.c_action_score, NULL, NULL, 
                       'Enrollment ' || p_enrollment_id || ': ' || NVL(TO_CHAR(v_old_score), 'NULL') || 
                       ' -> ' || v_new_score || ' (' || v_letter_grade || ')');
            
            p_message := 'Score saved: ' || v_new_score || ' (' || v_letter_grade || ')';
            v_count_scores_ok := v_count_scores_ok + 1;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error recording score: ' || SQLERRM;
    END record_score;

    -- ===========================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose: Recalculates and updates GPA per R7. Updates session counter.
    -- ===========================================
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER, 
        p_old_gpa    OUT NUMBER, 
        p_new_gpa    OUT NUMBER
    ) IS
        v_calculated_avg NUMBER;
        v_current_gpa    students.gpa%TYPE;
    BEGIN
        -- Get current stored GPA
        SELECT gpa INTO v_current_gpa 
        FROM students WHERE student_id = p_student_id;
        
        p_old_gpa := v_current_gpa;
        
        -- Calculate average from graded enrollments (R7)
        v_calculated_avg := student_average(p_student_id);
        
        -- If no graded courses, return current GPA unchanged
        IF v_calculated_avg IS NULL THEN
            p_new_gpa := v_current_gpa;
            RETURN;
        END IF;
        
        -- Apply R7 formula: avg_score / 25, capped at 4.00
        p_new_gpa := LEAST(ROUND(v_calculated_avg / reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max);
        
        -- Only update if GPA actually changed
        IF p_new_gpa != v_current_gpa THEN
            UPDATE students 
            SET gpa = p_new_gpa 
            WHERE student_id = p_student_id;
            
            log_action(reg_constants_pkg.c_action_gpa_update, p_student_id, NULL, 
                       'GPA changed from ' || v_current_gpa || ' to ' || p_new_gpa);
            
            v_count_gpa_upd := v_count_gpa_upd + 1;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
        WHEN OTHERS THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- ===========================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose: Prints session counters and start time.
    -- ===========================================
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Registrar Session Summary ===');
        DBMS_OUTPUT.PUT_LINE('Session started: ' || TO_CHAR(v_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Current semester: ' || v_current_semester);
        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_count_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_count_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_count_scores_ok);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_count_scores_rej);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_count_gpa_upd);
        DBMS_OUTPUT.PUT_LINE('===============================');
    END print_session_summary;

    -- ===========================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose: Zeros out all session counters.
    -- ===========================================
    PROCEDURE reset_session IS
    BEGIN
        v_count_enrolled   := 0;
        v_count_rejected   := 0;
        v_count_scores_ok  := 0;
        v_count_scores_rej := 0;
        v_count_gpa_upd    := 0;
        DBMS_OUTPUT.PUT_LINE('Session counters reset to zero.');
    END reset_session;

    -- ===========================================
    -- INITIALIZATION SECTION
    -- Runs ONCE when the package is first referenced in a session.
    -- Records start time, reads current semester, prints load message.
    -- ===========================================
BEGIN
    v_session_start := SYSTIMESTAMP;
    
    BEGIN
        SELECT DISTINCT semester INTO v_current_semester 
        FROM courses WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_current_semester := 'Unknown';
    END;
    
    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || v_current_semester);
END registrar_pkg;
/

-- ===========================================
-- VERIFICATION TEST BLOCK
-- Tests public interface, private access denial, and session state.
-- ===========================================
DECLARE
    v_msg VARCHAR2(200);
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing registrar_pkg ===');
    
    -- Test P1: Enroll by ID
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);
    
    -- Test P2: Enroll by code (overload)
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);
    
    -- Test P8: Record score
    DECLARE
        v_eid enrollments.enrollment_id%TYPE;
    BEGIN
        SELECT enrollment_id INTO v_eid 
        FROM enrollments WHERE student_id = 1010 AND course_id = 103;
        registrar_pkg.record_score(v_eid, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);
    END;
    
    -- Test P10: Recalculate GPA
    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('P10: ' || v_old || ' -> ' || v_new);
    
    -- Test P12: Print summary
    registrar_pkg.print_session_summary;
    
    -- Test P13: Reset and verify
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
    
    -- Rollback test changes
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Test changes rolled back.');
END;
/