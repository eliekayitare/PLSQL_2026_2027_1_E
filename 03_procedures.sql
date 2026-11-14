-- ============================================================================
-- R8: Autonomous Transaction Logging Procedure
-- ============================================================================



CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN VARCHAR2,
    p_message    IN VARCHAR2
) IS
    PRAGMA AUTONOMOUS_TRANSACTION; -- Allows logs to persist even if the main transaction rolls back
BEGIN
    INSERT INTO REGISTRAR_LOG (action, student_id, course_id, message)
    VALUES (p_action, p_student_id, p_course_id, p_message);
    
    COMMIT; -- Required to finalize the isolated autonomous block
END pr_log_action;
/




-- ============================================================================
-- R5: Mathematical Score Rounding to the Nearest 0.5
-- ============================================================================


CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        -- Multiplying by 2, rounding to the nearest integer, then dividing by 2 isolates steps of 0.5
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/



-- ============================================================================
-- R1, R2, R3, R4, R8: Student Enrollment Module
-- ============================================================================


-- ============================================================================
-- R1, R2, R3, R4, R8: Student Enrollment Module (Anti-Collision Safety PK Fix)
-- ============================================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id  IN NUMBER,
    p_course_id   IN VARCHAR2,
    p_status_msg  OUT VARCHAR2
) IS
    v_validation    VARCHAR2(200);
    v_seq_val       NUMBER;
    v_max_id        NUMBER;
    v_enrollment_id NUMBER;
BEGIN
    -- Evaluate the waterfall checklist function from Phase 1
    v_validation := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_validation = 'OK' THEN
        -- 1. Grab the next value from the sequence to advance it
        v_seq_val := ENROLLMENT_SEQ.NEXTVAL;
        
        -- 2. Find the highest existing ID in the table right now
        SELECT NVL(MAX(enrollment_id), 0) INTO v_max_id FROM enrollments;
        
        -- 3. Safety Check: If the sequence value is lower than the max table ID, 
        --    manually override it to prevent unique constraint crashes.
        IF v_seq_val <= v_max_id THEN
            v_enrollment_id := v_max_id + 1;
        ELSE
            v_enrollment_id := v_seq_val;
        END IF;

        -- Perform the insertion using the safe, collision-free ID
        INSERT INTO enrollments (enrollment_id, student_id, course_id, status, score, grade)
        VALUES (v_enrollment_id, p_student_id, p_course_id, 'Enrolled', NULL, NULL);
        
        p_status_msg := 'SUCCESS: Student enrolled successfully.';
        
        -- Run the autonomous log tracking tool
        pr_log_action('ENROLL_SUCCESS', p_student_id, p_course_id, p_status_msg);
    ELSE
        -- Rejection route
        p_status_msg := v_validation;
        pr_log_action('ENROLL_REJECT', p_student_id, p_course_id, p_status_msg);
    END IF;
END pr_enroll_student;
/

-- ============================================================================
-- R5, R6, R8: Record and Grade Individual Student Course Scores
-- ============================================================================


CREATE OR REPLACE PROCEDURE pr_record_score (
    p_student_id IN NUMBER,
    p_course_id  IN VARCHAR2,
    p_score      IN NUMBER
) IS
    v_rounded_score NUMBER := p_score;
    v_letter_grade  VARCHAR2(2);
    v_log_msg       VARCHAR2(500);
BEGIN
    -- Boundary check configuration
    IF p_score < 0 OR p_score > 100 THEN
        RAISE_APPLICATION_ERROR(-20001, 'Score must be between 0 and 100.');
    END IF;
    
    -- Execute mathematical 0.5 rounding procedure
    pr_round_score(v_rounded_score);
    
    -- Evaluate corresponding letter grade using Phase 1 helper
    v_letter_grade := fn_letter_grade(v_rounded_score);
    
    -- Perform table mutation update
    UPDATE enrollments
    SET score = v_rounded_score,
        grade = v_letter_grade
    WHERE student_id = p_student_id 
      AND course_id = p_course_id 
      AND status = 'Enrolled';
      
    -- Verify if an enrollment row actually matched and mutated
    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20002, 'Active enrollment record not found for student/course combination.');
    END IF;
    
    -- Log the structural mutation update details
    v_log_msg := 'Score recorded: ' || v_rounded_score || ' (' || v_letter_grade || ')';
    pr_log_action('SCORE_UPDATE', p_student_id, p_course_id, v_log_msg);
END pr_record_score;
/


-- ============================================================================
-- R7, R8: Compute and Sync Single-Student Cumulative GPA Metrics
-- ============================================================================


CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER
) IS
    v_average   NUMBER;
    v_new_gpa   NUMBER;
    v_old_gpa   NUMBER;
    v_log_msg   VARCHAR2(500);
BEGIN
    -- Fetch the student's mathematical mean across graded sessions
    v_average := fn_student_average(p_student_id);
    
    -- Compute GPA scaling logic (R7: Average divided by 25, capped at 4.00, 2 decimals)
    v_new_gpa := ROUND(v_average / 25, 2);
    IF v_new_gpa > 4.00 THEN
        v_new_gpa := 4.00;
    END IF;
    
    -- Check old value to confirm if database mutation update is required
    SELECT gpa INTO v_old_gpa FROM students WHERE student_id = p_student_id;
    
    IF v_old_gpa IS NULL OR v_old_gpa != v_new_gpa THEN
        UPDATE students
        SET gpa = v_new_gpa
        WHERE student_id = p_student_id;
        
        -- Log GPA transformation metric shifts
        v_log_msg := 'GPA updated from ' || NVL(TO_CHAR(v_old_gpa, '9.99'), 'NULL') || ' to ' || TO_CHAR(v_new_gpa, '9.99');
        pr_log_action('GPA_UPDATE', p_student_id, NULL, v_log_msg);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'Student ID not found for GPA calculation.');
END pr_recalculate_gpa;
/
