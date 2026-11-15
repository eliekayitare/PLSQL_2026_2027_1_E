
-- ==============================================================================
-- 04_batch_and_reports.sql
-- Phase 3: Batch Processing and Reports with Cursors
-- ==============================================================================

-- ==============================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose: Bulk recalculates GPAs for active students meeting grading thresholds
-- Params : p_min_graded IN (default 1), p_changed OUT, p_unchanged OUT
-- Rules  : Cursor FOR loop
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

 
    FOR rec_student IN (
        SELECT s.student_id
        FROM students s
        LEFT JOIN enrollments e ON s.student_id = e.student_id AND e.score IS NOT NULL
        WHERE s.status = 'Active'
        GROUP BY s.student_id
        HAVING COUNT(e.score) >= p_min_graded
    ) LOOP
        
        pr_recalculate_gpa(rec_student.student_id, v_old_gpa, v_new_gpa);
        
        IF NVL(v_old_gpa, -1) != v_new_gpa THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END;
/

-- ==============================================================================
-- PROCEDURE: pr_course_report
-- Purpose: Generates a department-level grading and enrollment capacity report
-- Params : p_department IN (default NULL for all departments)
-- Rules  : Explicit outer cursor, parameterized inner cursor, CASE counting
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE p_department IS NULL OR department = p_department;
        
    v_course_id   courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor  courses.instructor%TYPE;
    
   
    CURSOR c_enrollments (p_cid NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_cid AND score IS NOT NULL;
        
    v_seats_left NUMBER;
    v_num_graded NUMBER;
    v_sum_score  NUMBER;
    v_avg_score  NUMBER;
    

    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
    
   
    v_tot_courses NUMBER := 0;
    v_tot_graded  NUMBER := 0;
    v_tot_a NUMBER := 0; 
    v_tot_b NUMBER := 0; 
    v_tot_c NUMBER := 0; 
    v_tot_d NUMBER := 0;
    v_tot_f NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('====================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_course_code, v_course_name, v_instructor;
        EXIT WHEN c_courses%NOTFOUND;
        
        v_tot_courses := v_tot_courses + 1;
        v_seats_left := fn_seats_left(v_course_id);
        
        v_num_graded := 0; 
        v_sum_score := 0;
        v_a := 0; v_b := 0; 
        v_c := 0; v_d := 0;
        v_f := 0;
        
       
        FOR rec_enroll IN c_enrollments(v_course_id) LOOP
            v_num_graded := v_num_graded + 1;
            v_tot_graded := v_tot_graded + 1;
            v_sum_score := v_sum_score + rec_enroll.score;
            
          
            CASE fn_letter_grade(rec_enroll.score)
                WHEN 'A' THEN v_a := v_a + 1; v_tot_a := v_tot_a + 1;
                WHEN 'B' THEN v_b := v_b + 1; v_tot_b := v_tot_b + 1;
                WHEN 'C' THEN v_c := v_c + 1; v_tot_c := v_tot_c + 1;
                WHEN 'D' THEN v_d := v_d + 1; v_tot_d := v_tot_d + 1;
                WHEN 'F' THEN v_f := v_f + 1; v_tot_f := v_tot_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;
        
        IF v_num_graded > 0 THEN
            v_avg_score := ROUND(v_sum_score / v_num_graded, 2);
        ELSE
            v_avg_score := 0;
        END IF;
        
        DBMS_OUTPUT.PUT_LINE(v_course_code || ' - ' || v_course_name || ' (Instructor: ' || v_instructor || ')');
        DBMS_OUTPUT.PUT_LINE('  Capacity   : Seats Left: ' || NVL(TO_CHAR(v_seats_left), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Performance: Graded: ' || v_num_graded || ' | Avg Score: ' || v_avg_score);
        DBMS_OUTPUT.PUT_LINE('  Grades     : A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
        
    END LOOP;
    CLOSE c_courses;
    
    
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTALS');
    DBMS_OUTPUT.PUT_LINE('Total Courses: ' || v_tot_courses || ' | Total Graded: ' || v_tot_graded);
    DBMS_OUTPUT.PUT_LINE('Total Grades : A:' || v_tot_a || ' B:' || v_tot_b || ' C:' || v_tot_c || ' D:' || v_tot_d || ' F:' || v_tot_f);
    DBMS_OUTPUT.PUT_LINE('====================================================');
END;
/


-- ==============================================================================
-- Test Executions
-- Author: SEBATWARE BONNY ID: 28321
-- ==============================================================================
SET SERVEROUTPUT ON;

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- 1. Call pr_recalculate_all_gpas with default notation
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA Default Run -> Changed: ' || v_changed || ', Unchanged: ' || v_unchanged);
    
    -- 2. Call pr_recalculate_all_gpas with named notation (p_min_graded => 3)
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA Threshold 3 Run -> Changed: ' || v_changed || ', Unchanged: ' || v_unchanged);
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    
    -- 3. Call pr_course_report with positional notation
    pr_course_report('Computer Science');
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    
    -- 4. Call pr_course_report with named notation
    pr_course_report(p_department => 'English');
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    
    -- 5. Call pr_course_report with no argument
    pr_course_report();
END;
/

-- NOTE: I DOCUMENTED THE RESULT IN MY PDF REPORT








