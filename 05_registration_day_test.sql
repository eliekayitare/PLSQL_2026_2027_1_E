SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_status_msg   VARCHAR2(4000);
    v_test_student NUMBER;
    v_test_course  VARCHAR2(10);
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('            STARTING AUCA REGISTRAR INTEGRATION DAY SIMULATION                  ');
    DBMS_OUTPUT.PUT_LINE('================================================================================');

    -- SAFE FIX: Find an active student and a course with ZERO relationship history
    BEGIN
        SELECT s.student_id, c.course_id
        INTO v_test_student, v_test_course
        FROM students s
        CROSS JOIN courses c
        WHERE s.status = 'Active'
          AND NOT EXISTS (
              SELECT 1 
              FROM enrollments e 
              WHERE e.student_id = s.student_id 
                AND e.course_id = c.course_id
          )
          AND ROWNUM = 1; -- Grabs the first pristine pair
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20009, 'Simulation Aborted: No clean student/course pairs available for fresh enrollment test.');
    END;

    -- ============================================================================
    -- CASE 1: PROVE SUCCESSFUL ENROLLMENT FLOW (R1, R2, R3, R8)
    -- ============================================================================
    DBMS_OUTPUT.PUT_LINE('Executing Case 1: Testing clean, valid enrollment workflow...');
    DBMS_OUTPUT.PUT_LINE('-> Trying Student ID: ' || v_test_student || ' with Course: ' || v_test_course);
    pr_enroll_student(v_test_student, v_test_course, v_status_msg);
    DBMS_OUTPUT.PUT_LINE('-> Result: ' || v_status_msg);
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- ============================================================================
    -- CASE 2: PROVE DUPLICATE ENROLLMENT REJECTION GATE (R2, R8)
    -- ============================================================================
    DBMS_OUTPUT.PUT_LINE('Executing Case 2: Attempting duplicate enrollment on same student/course...');
    pr_enroll_student(v_test_student, v_test_course, v_status_msg);
    DBMS_OUTPUT.PUT_LINE('-> Result: ' || v_status_msg);
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- ============================================================================
    -- CASE 3: PROVE SCORE ROUNDING AND LETTER GRADE TRANSFORMS (R5, R6, R8)
    -- ============================================================================
    DBMS_OUTPUT.PUT_LINE('Executing Case 3: Recording fractional numeric score (e.g., 87.3 -> 87.5)...');
    pr_record_score(v_test_student, v_test_course, 87.3);
    
    -- Verify values using our inline functions inside a clean verification check
    DBMS_OUTPUT.PUT_LINE('-> Verification: Rounded Score is ' || fn_student_average(v_test_student) || 
                         ' | Letter Grade assigned is ' || fn_letter_grade(fn_student_average(v_test_student)));
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- ============================================================================
    -- CASE 4: PROVE GPA RECALCULATION & SCORE RANGE CHECK (R5, R7, R8)
    -- ============================================================================
    DBMS_OUTPUT.PUT_LINE('Executing Case 4a: Updating student profile GPA calculation metric vectors...');
    pr_recalculate_gpa(v_test_student);
    
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Executing Case 4b: Boundary testing score matrix limits with invalid input (105)...');
        pr_record_score(v_test_student, v_test_course, 105);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('-> Caught Expected Boundary Exception: ' || SQLERRM);
    END;
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- ============================================================================
    -- CASE 5: RUN ANALYTICAL MANAGEMENT REPORTS AND BATCH SYSTEMS
    -- ============================================================================
    DBMS_OUTPUT.PUT_LINE('Executing Case 5a: Triggering global batch recalculation routine...');
    pr_recalculate_all_gpas;
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
    
    DBMS_OUTPUT.PUT_LINE('Executing Case 5b: Generating systemic department-level monitoring report...');
    pr_course_report(SUBSTR(v_test_course, 1, 2));
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- ============================================================================
    -- TRANSACTION SAFETY SWITCH: CLEAN ROLLBACK COMMAND (R9)
    -- ============================================================================
    DBMS_OUTPUT.PUT_LINE('Simulation sequence finished successfully. Executing safety transaction rollback...');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Database structural data cleanly reverted. Tests Completed.');
    DBMS_OUTPUT.PUT_LINE('================================================================================');

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('CRITICAL SYSTEM SIMULATION ERROR OCCURRED: ' || SQLERRM);
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Safety rollback executed on error exception cascade.');
END;
/
