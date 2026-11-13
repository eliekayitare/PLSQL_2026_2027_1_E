SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action (2.1)
-- Purpose : Inserts a structured audit log entry into REGISTRAR_LOG using 
--           an autonomous transaction so logs persist even if outer transactions roll back.
-- Rules   : R8 (Comprehensive Audit Logging)
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
)
IS
    PRAGMA AUTONOMOUS_TRANSACTION;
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
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END pr_log_action;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Returns : Updated score through p_score
-- Rules   : R5
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('Rounded Score: ' || v_score);
END;
/


-- ===========================================
-- PROCEDURE: pr_enroll_student (2.3)
-- Purpose : Orchestrates student course registration by evaluating eligibility 
--           rules, managing enrollment inserts, logging outcomes, and returning status messages.
-- Params  : p_student_id IN NUMBER - Target student identifier
--           p_course_id  IN NUMBER - Target course identifier
--           p_message    OUT VARCHAR2 - Execution result message
-- Rules   : R1, R2, R3, R4, R8
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
)
IS
    v_validation_result VARCHAR2(100);
    v_student_name      VARCHAR2(100);
    v_course_code       VARCHAR2(20);
BEGIN
    -- 1. Evaluate eligibility via Phase 1 function
    v_validation_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_validation_result = 'OK' THEN
        -- Retrieve student full name and course code for the success message
        SELECT first_name || ' ' || last_name 
          INTO v_student_name 
          FROM students 
         WHERE student_id = p_student_id;

        SELECT course_code 
          INTO v_course_code 
          FROM courses 
         WHERE course_id = p_course_id;

        -- Insert enrollment record with Active status and null grades/scores
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            status,
            enrollment_date,
            score,
            grade
        ) VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            'Active',
            SYSDATE,
            NULL,
            NULL
        );

        -- Log successful enrollment audit trail (Rule R8)
        pr_log_action(
            p_action     => 'ENROLL',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'Successfully enrolled student in course ID ' || p_course_id
        );
        
        COMMIT;

        -- Format success message
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        -- Log rejection audit trail with reason in details (Rule R8)
        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'Enrollment rejected due to: ' || v_validation_result
        );
        
        COMMIT;

        -- Format rejection message
        p_message := 'Rejected: ' || v_validation_result;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'System error during enrollment: ' || SQLERRM
        );
        p_message := 'Rejected: System error - ' || SQLERRM;
        RAISE;
END pr_enroll_student;
/

SET SERVEROUTPUT ON;

DECLARE
    v_msg VARCHAR2(200);
BEGIN
    -- Test enrollment with sample student and course IDs
    pr_enroll_student(
        p_student_id => 1001,
        p_course_id  => 101,
        p_message    => v_msg
    );
    
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/


-- ===========================================
-- PROCEDURE: pr_record_score (2.4)
-- Purpose : Validates, rounds, and records student exam scores and letter grades,
--           handling non-existent enrollments and logging success/rejection events.
-- Params  : p_enrollment_id IN NUMBER - Target enrollment identifier
--           p_score         IN NUMBER - Raw input score
--           p_message       OUT VARCHAR2 - Execution result message
-- Rules   : R5, R6, R8
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_score      NUMBER := p_score;
    v_old_score  NUMBER;
    v_grade      VARCHAR2(5);
    v_student_id NUMBER;
    v_course_id  NUMBER;
BEGIN
    -- 1. Validate score range (0 to 100) per Rule R5
    IF v_score < 0 OR v_score > 100 THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Score rejected: ' || p_score || ' is outside valid range [0-100].'
        );
        COMMIT;
        p_message := 'Rejected: Score must be between 0 and 100.';
        RETURN;
    END IF;

    -- 2. Check if enrollment exists and retrieve foreign keys / old score
    BEGIN
        SELECT student_id, course_id, score
          INTO v_student_id, v_course_id, v_old_score
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action(
                p_action     => 'SCORE_REJECTED',
                p_student_id => NULL,
                p_course_id  => NULL,
                p_details    => 'Score rejected: Enrollment ID ' || p_enrollment_id || ' does not exist.'
            );
            COMMIT;
            p_message := 'Rejected: Enrollment ID does not exist.';
            RETURN;
    END;

    -- 3. Round the score using pr_round_score (R5)
    pr_round_score(v_score);

    -- 4. Derive letter grade using fn_letter_grade (R6)
    v_grade := fn_letter_grade(v_score);

    -- 5. Update the enrollment record
    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    -- Detect missing record via SQL%ROWCOUNT (fallback safety check)
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'Score rejected: Enrollment ID ' || p_enrollment_id || ' not found during update.'
        );
        COMMIT;
        p_message := 'Rejected: Enrollment ID does not exist.';
        RETURN;
    END IF;

    -- 6. Log successful score recording with old and new score details (R8)
    pr_log_action(
        p_action     => 'SCORE',
        p_student_id => v_student_id,
        p_course_id  => v_course_id,
        p_details    => 'Score recorded. Old score: ' || NVL(TO_CHAR(v_old_score), 'None') || ', New score: ' || v_score || ', Grade: ' || v_grade
    );

    COMMIT;

    -- 7. Return success message
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'System error during score recording: ' || SQLERRM
        );
        p_message := 'Rejected: System error - ' || SQLERRM;
        RAISE;
END pr_record_score;
/


SET SERVEROUTPUT ON;

DECLARE
    v_msg VARCHAR2(200);
BEGIN
    -- Test recording a score for a valid enrollment ID (e.g., ID 1 with raw score 87.3)
    pr_record_score(
        p_enrollment_id => 1,
        p_score         => 87.3,
        p_message       => v_msg
    );
    
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa (2.5)
-- Purpose : Recalculates student GPA using average scores (Rule R7), 
--           updates the STUDENTS table if changes occur, and logs the update.
-- Params  : p_student_id IN NUMBER - Target student identifier
--           p_old_gpa    OUT NUMBER - Previous GPA value
--           p_new_gpa    OUT NUMBER - Recalculated GPA value
-- Rules   : R7, R8
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
)
IS
    v_avg_score NUMBER;
BEGIN
    -- 1. Retrieve current GPA from STUDENTS table
    SELECT NVL(gpa, 0.00)
      INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    -- 2. Get student cumulative average percentage using Phase 1 function
    v_avg_score := fn_student_average(p_student_id);

    -- 3. If student has no graded courses, return current GPA for both and exit
    IF v_avg_score IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    -- 4. Apply Rule R7: Convert average percentage to 4.0 scale rounded to 2 decimal places
    p_new_gpa := ROUND((v_avg_score / 100) * 4, 2);

    -- 5. If GPA has changed, update STUDENTS table and log action (Rule R8)
    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA recalculated. Old GPA: ' || TO_CHAR(p_old_gpa, 'FM999.00') || ', New GPA: ' || TO_CHAR(p_new_gpa, 'FM999.00')
        );
        
        COMMIT;
    ELSE
        -- No change in GPA, keep values aligned
        p_new_gpa := p_old_gpa;
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
        ROLLBACK;
        pr_log_action(
            p_action     => 'GPA_UPDATE_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA recalculation failed: Student ID ' || p_student_id || ' does not exist.'
        );
        COMMIT;
    WHEN OTHERS THEN
        ROLLBACK;
        pr_log_action(
            p_action     => 'GPA_UPDATE_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'System error during GPA recalculation: ' || SQLERRM
        );
        RAISE;
END pr_recalculate_gpa;
/

SET SERVEROUTPUT ON;

DECLARE
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    -- Test recalculating GPA for a student (e.g., student ID 1001)
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old,
        p_new_gpa    => v_new
    );
    
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old || ' | New GPA: ' || v_new);
END;
/