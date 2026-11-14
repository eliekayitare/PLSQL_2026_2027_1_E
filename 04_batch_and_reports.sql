-- ============================================================================
-- R7, R8: Global Batch Cursor System to Sync All Student Records
-- ============================================================================


CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas IS
    -- Explicit cursor to capture all students with an Active operational matrix status
    CURSOR cur_active_students IS
        SELECT student_id 
        FROM students 
        WHERE status = 'Active';
        
    v_updated_count NUMBER := 0;
    v_total_count   NUMBER := 0;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_log_msg       VARCHAR2(1000);
BEGIN
    -- Iterate through active records cleanly using an implicit cursor FOR loop
    FOR r_student IN cur_active_students LOOP
        v_total_count := v_total_count + 1;
        
        -- Capture baseline prior to running single-row evaluation logic
        SELECT gpa INTO v_old_gpa FROM students WHERE student_id = r_student.student_id;
        
        -- Trigger Phase 2 evaluation procedure to run systemic checks and updates
        pr_recalculate_gpa(r_student.student_id);
        
        -- Fetch post-execution state to crosscheck if a mutation occurred
        SELECT gpa INTO v_new_gpa FROM students WHERE student_id = r_student.student_id;
        
        IF NVL(v_old_gpa, -1) != NVL(v_new_gpa, -1) THEN
            v_updated_count := v_updated_count + 1;
        END IF;
    END LOOP;
    
    -- Format and dispatch systemic batch operation results to the logs
    v_log_msg := 'Batch execution completed. Swept ' || v_total_count || 
                 ' active profiles. Structural updates pushed to ' || v_updated_count || ' records.';
                 
    pr_log_action('BATCH_SUMMARY', NULL, NULL, v_log_msg);
    
    -- Display details to server logs for validation transparency
    DBMS_OUTPUT.PUT_LINE(v_log_msg);
END pr_recalculate_all_gpas;
/



-- ============================================================================
-- Advanced Metrics Engine: Nested Parameterized Cursor Processing Layout
-- ============================================================================


CREATE OR REPLACE PROCEDURE pr_course_report (
    p_dept_prefix IN VARCHAR2
) IS
    -- Outer Cursor: Isolates courses matching the specific department signature block
    CURSOR cur_courses IS
        SELECT course_id, course_name, max_students
        FROM courses
        WHERE course_id LIKE p_dept_prefix || '%'
        ORDER BY course_id;
        
    -- Inner Cursor: Dynamic parameterized structure isolating graded rows per course iteration
    CURSOR cur_roster (p_cid VARCHAR2) IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = p_cid 
          AND status = 'Enrolled'
        ORDER BY student_id;
        
    -- Accumulator metrics allocation space
    v_enroll_count  NUMBER;
    v_avg_score     NUMBER;
    v_count_a       NUMBER;
    v_count_b       NUMBER;
    v_count_c       NUMBER;
    v_count_d       NUMBER;
    v_count_f       NUMBER;
    v_count_pending NUMBER;
    
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('AUCA ACADEMIC PERFORMANCE SUMMARY REPORT - DEPT: ' || UPPER(p_dept_prefix));
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    
    -- Execute Outer Loop tracking registered courses
    
    FOR r_course IN cur_courses LOOP
        -- Zero out accumulators for fresh calculation matrix tracking
        v_enroll_count  := 0;
        v_avg_score     := 0;
        v_count_a       := 0;
        v_count_b       := 0;
        v_count_c       := 0;
        v_count_d       := 0;
        v_count_f       := 0;
        v_count_pending := 0;
        
        DBMS_OUTPUT.PUT_LINE('Course: ' || r_course.course_id || ' - ' || r_course.course_name);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('  ST_ID    | NAME                                     | SCORE | GRADE');
        DBMS_OUTPUT.PUT_LINE('  -------- | ---------------------------------------- | ----- | -----');
        
        -- Execute Parameterized Inner Loop tracking rosters directly attached to target context
        FOR r_student IN cur_roster(r_course.course_id) LOOP
            v_enroll_count := v_enroll_count + 1;
            
            -- Sort grades into clean operational metrics histograms using a standard CASE switch framework
            CASE r_student.grade
                WHEN 'A' THEN v_count_a := v_count_a + 1;
                WHEN 'B' THEN v_count_b := v_count_b + 1;
                WHEN 'C' THEN v_count_c := v_count_c + 1;
                WHEN 'D' THEN v_count_d := v_count_d + 1;
                WHEN 'F' THEN v_count_f := v_count_f + 1;
                ELSE v_count_pending := v_count_pending + 1;
            END CASE;
            
            -- Display formatted line item data blocks using the helper from Phase 1
            DBMS_OUTPUT.PUT_LINE(
                '  ' || RPAD(TO_CHAR(r_student.student_id), 8) || ' | ' ||
                RPAD(fn_student_name(r_student.student_id), 40) || ' | ' ||
                LPAD(NVL(TO_CHAR(r_student.score, '999.9'), '  N/A'), 5) || ' | ' ||
                LPAD(NVL(r_student.grade, '-'), 3)
            );
        END LOOP;
        
        -- Pull analytical averages dynamically across localized rows
        SELECT AVG(score) INTO v_avg_score 
        FROM enrollments 
        WHERE course_id = r_course.course_id AND status = 'Enrolled' AND score IS NOT NULL;
        
        -- Output summary parameters block for the parsed course segment
        DBMS_OUTPUT.PUT_LINE('  ------------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('  Total Active Registrations: ' || v_enroll_count || ' / Max Allowed: ' || r_course.max_students);
        DBMS_OUTPUT.PUT_LINE('  Class Performance Mean    : ' || NVL(TO_CHAR(v_avg_score, '99.99'), 'No grades recorded yet'));
        DBMS_OUTPUT.PUT_LINE('  Grade Distribution Curve  : [A: ' || v_count_a || '] [B: ' || v_count_b || 
                             '] [C: ' || v_count_c || '] [D: ' || v_count_d || '] [F: ' || v_count_f || 
                             '] [Pending: ' || v_count_pending || ']');
        DBMS_OUTPUT.PUT_LINE('================================================================================');
    END LOOP;
END pr_course_report;
/
