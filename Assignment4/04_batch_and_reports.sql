CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_changed_count   NUMBER := 0;
    v_unchanged_count NUMBER := 0;
    v_graded_count    NUMBER;
    v_old_gpa         STUDENTS.gpa%TYPE;
    v_new_gpa         STUDENTS.gpa%TYPE;
BEGIN
    -- Cursor FOR loop over all Active students
    FOR r_student IN (
        SELECT student_id 
          FROM students 
         WHERE UPPER(status) = 'ACTIVE'
    ) LOOP
        -- Count how many graded courses this student has
        SELECT COUNT(*)
          INTO v_graded_count
          FROM enrollments
         WHERE student_id = r_student.student_id
           AND score IS NOT NULL;
           
        -- Check if student meets the minimum graded threshold
        IF v_graded_count >= p_min_graded THEN
            -- Recalculate GPA using the Phase 2.5 procedure
            pr_recalculate_gpa(
                p_student_id => r_student.student_id,
                p_old_gpa    => v_old_gpa,
                p_new_gpa    => v_new_gpa
            );
            
            -- Track whether the stored GPA changed or stayed identical
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                v_changed_count := v_changed_count + 1;
            ELSE
                v_unchanged_count := v_unchanged_count + 1;
            END IF;
        END IF;
    END LOOP;
    
    -- Assign results to OUT parameters
    p_changed   := v_changed_count;
    p_unchanged := v_unchanged_count;
    
    DBMS_OUTPUT.PUT_LINE('--- Batch GPA Recalculation Report ---');
    DBMS_OUTPUT.PUT_LINE('Minimum Graded Threshold: ' || p_min_graded);
    DBMS_OUTPUT.PUT_LINE('GPAs Updated/Changed:     ' || p_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs Unchanged:           ' || p_unchanged);
    
EXCEPTION
    WHEN OTHERS THEN
        pr_log_action('BATCH_GPA_ERROR', NULL, NULL, SQLERRM);
        RAISE;
END pr_recalculate_all_gpas;
/


SET SERVEROUTPUT ON;

DECLARE
    v_chg  NUMBER;
    v_unch NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== TEST 1: Default Parameter (p_min_graded DEFAULT 1) ===');
    pr_recalculate_all_gpas(
        p_changed   => v_chg, 
        p_unchanged => v_unch
    );
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== TEST 2: Named Notation (p_min_graded => 3) ===');
    pr_recalculate_all_gpas(
        p_min_graded => 3, 
        p_changed    => v_chg, 
        p_unchanged  => v_unch
    );
END;
/


SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '*** TEST 1: Positional Notation for Computer Science ***');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '*** TEST 2: Named Notation for English ***');
    pr_course_report(p_department => 'English');

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '*** TEST 3: No Argument (All Departments) ***');
    pr_course_report();
END;
/