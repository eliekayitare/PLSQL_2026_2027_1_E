-- ============================================================================
-- PHASE 3: Batch Processing and Reports with Cursors
-- Student: Leon Christian | ID: 26478
-- Assignment 4: The AUCA Registrar Module
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose: Recalculates GPA for all Active students with >= p_min_graded courses.
-- Params : p_min_graded IN NUMBER DEFAULT 1 (min graded courses required)
--          p_changed    OUT NUMBER (count of GPAs that changed)
--          p_unchanged  OUT NUMBER (count of GPAs that stayed same)
-- Rules  : R7, R8
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    CURSOR c_active_students IS
        SELECT student_id FROM students WHERE status = 'Active';
        
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_graded_count NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;
    
    FOR r_student IN c_active_students LOOP
        -- Check if student has enough graded courses
        SELECT COUNT(*) INTO v_graded_count
        FROM enrollments 
        WHERE student_id = r_student.student_id AND score IS NOT NULL;
        
        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r_student.student_id, v_old_gpa, v_new_gpa);
            
            IF v_old_gpa != v_new_gpa THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose: Generates a detailed performance report for courses in a department.
-- Params : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules  : Uses explicit outer cursor + parameterized inner cursor FOR loop
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    -- Outer explicit cursor for courses
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students, department
        FROM courses
        WHERE (p_department IS NULL OR department = p_department)
        ORDER BY department, course_code;
        
    -- Inner parameterized cursor for enrollments
    CURSOR c_enrollments(p_cid NUMBER) IS
        SELECT score FROM enrollments WHERE course_id = p_cid;
        
    r_course       c_courses%ROWTYPE;
    v_seats_left   NUMBER;
    v_graded       NUMBER;
    v_total_score  NUMBER;
    v_avg_score    NUMBER;
    v_label        VARCHAR2(20);
    v_a_count      NUMBER;
    v_b_count      NUMBER;
    v_c_count      NUMBER;
    v_d_count      NUMBER;
    v_f_count      NUMBER;
    v_dept_total   NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('COURSE PERFORMANCE REPORT');
    IF p_department IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ALL DEPARTMENTS');
    END IF;
    DBMS_OUTPUT.PUT_LINE('========================================');
    
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO r_course;
        EXIT WHEN c_courses%NOTFOUND;
        
        -- Reset counters for each course
        v_seats_left := fn_seats_left(r_course.course_id);
        v_graded := 0;
        v_total_score := 0;
        v_a_count := 0;
        v_b_count := 0;
        v_c_count := 0;
        v_d_count := 0;
        v_f_count := 0;
        
        -- Process enrollments using inner cursor FOR loop
        FOR r_enr IN c_enrollments(r_course.course_id) LOOP
            IF r_enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + r_enr.score;
                
                -- Count grade distribution using fn_letter_grade
                CASE fn_letter_grade(r_enr.score)
                    WHEN 'A' THEN v_a_count := v_a_count + 1;
                    WHEN 'B' THEN v_b_count := v_b_count + 1;
                    WHEN 'C' THEN v_c_count := v_c_count + 1;
                    WHEN 'D' THEN v_d_count := v_d_count + 1;
                    WHEN 'F' THEN v_f_count := v_f_count + 1;
                END CASE;
            END IF;
        END LOOP;
        
        -- Calculate average and label
        IF v_graded > 0 THEN
            v_avg_score := ROUND(v_total_score / v_graded, 1);
            v_label := CASE
                WHEN v_avg_score >= 85 THEN 'Strong'
                WHEN v_avg_score >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;
        ELSE
            v_avg_score := 0;
            v_label := 'No results yet';
        END IF;
        
        -- Print course details
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(r_course.course_code || ': ' || r_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || r_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats Left: ' || v_seats_left || '/' || r_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded || ' | Avg Score: ' || v_avg_score || ' | Label: ' || v_label);
        DBMS_OUTPUT.PUT_LINE('Distribution - A:' || v_a_count || ' B:' || v_b_count || ' C:' || v_c_count || ' D:' || v_d_count || ' F:' || v_f_count);
        
        v_dept_total := v_dept_total + v_graded;
    END LOOP;
    CLOSE c_courses;
    
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('TOTAL GRADED ENROLLMENTS: ' || v_dept_total);
    DBMS_OUTPUT.PUT_LINE('========================================');
END pr_course_report;
/

-- ===========================================
-- VERIFICATION TEST BLOCK
-- Tests both procedures without committing (Rule R9 compliance)
-- ===========================================
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing Phase 3 Procedures ===');
    
    -- Test pr_recalculate_all_gpas with default parameter
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('T1 - Recalc All (default): Changed=' || v_changed || ', Unchanged=' || v_unchanged);
    
    -- Test pr_recalculate_all_gpas with named notation (min 3 graded)
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('T2 - Recalc All (min 3): Changed=' || v_changed || ', Unchanged=' || v_unchanged);
    
    -- Test pr_course_report for Computer Science (positional notation)
    DBMS_OUTPUT.PUT_LINE('');
    pr_course_report('Computer Science');
    
    -- Rollback any test changes (though these procs shouldn't change data permanently)
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Test completed and rolled back.');
END;
/