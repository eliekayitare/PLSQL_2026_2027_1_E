SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 3: Batch Processing and Reports
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Loops through Active students and recalculates GPAs
-- Params : p_min_graded IN (default 1), p_changed OUT, p_unchanged OUT
-- Rules : R7, R9
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
) IS
    v_graded_count NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    -- Cursor FOR loop over all Active students
    FOR stu IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
        
        -- Check how many graded courses the student has
        SELECT COUNT(*) INTO v_graded_count 
        FROM enrollments 
        WHERE student_id = stu.student_id AND score IS NOT NULL;

        -- Only process if they meet the minimum graded requirement
        IF v_graded_count >= p_min_graded THEN
            -- Call the procedure from Phase 2!
            pr_recalculate_gpa(stu.student_id, v_old_gpa, v_new_gpa);
            
            -- Count if it changed or not
            IF v_old_gpa != v_new_gpa THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Prints a detailed report of courses and grades
-- Params : p_department IN (default NULL means all)
-- Rules : R9
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
    
    -- Explicit Outer Cursor (as required by the prompt)
    CURSOR c_courses IS 
        SELECT course_id, course_code, course_name, instructor 
        FROM courses 
        WHERE (p_department IS NULL OR department = p_department)
        ORDER BY course_code;
        
    v_course_rec c_courses%ROWTYPE;
    
    -- Variables for calculations
    v_graded NUMBER;
    v_avg_score NUMBER;
    v_count_a NUMBER;
    v_count_b NUMBER;
    v_count_c NUMBER;
    v_count_d NUMBER;
    v_count_f NUMBER;
    
BEGIN
    -- Explicit OPEN and FETCH
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_rec;
        EXIT WHEN c_courses%NOTFOUND;
        
        -- Reset counters for each new course
        v_graded := 0; v_avg_score := 0; 
        v_count_a := 0; v_count_b := 0; v_count_c := 0; v_count_d := 0; v_count_f := 0;
        
        -- Inner Cursor with parameter (as required by the prompt)
        FOR enr IN (SELECT score, grade FROM enrollments WHERE course_id = v_course_rec.course_id) LOOP
            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_avg_score := v_avg_score + enr.score;
                
                -- Count grade distribution using CASE
                CASE enr.grade
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    WHEN 'F' THEN v_count_f := v_count_f + 1;
                    ELSE NULL; -- Ignore null grades
                END CASE;
            END IF;
        END LOOP;
        
        -- Calculate average (prevent division by zero)
        IF v_graded > 0 THEN
            v_avg_score := v_avg_score / v_graded;
        ELSE
            v_avg_score := 0;
        END IF;
        
        -- Print the course report
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_rec.course_code || ' - ' || v_course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor: ' || v_course_rec.instructor);
        DBMS_OUTPUT.PUT_LINE('  Seats Left: ' || fn_seats_left(v_course_rec.course_id));
        DBMS_OUTPUT.PUT_LINE('  Graded: ' || v_graded || ' | Avg: ' || ROUND(v_avg_score, 2));
        DBMS_OUTPUT.PUT_LINE('  Distribution: A:' || v_count_a || ' B:' || v_count_b || ' C:' || v_count_c || ' D:' || v_count_d || ' F:' || v_count_f);
        DBMS_OUTPUT.PUT_LINE('---');
        
    END LOOP;
    CLOSE c_courses;
    
    -- Department total line
    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Report Complete: ALL Departments');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Report Complete for Department: ' || p_department);
    END IF;
END;
/

-- ===========================================
-- PHASE 3 TEST BLOCK
-- ===========================================
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing pr_recalculate_all_gpas ===');
    
    -- First run: default (p_min_graded = 1)
    DBMS_OUTPUT.PUT_LINE('Run 1 (Default):');
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);
    
    -- Second run: named notation (p_min_graded => 3)
    DBMS_OUTPUT.PUT_LINE('Run 2 (Named Notation, min 3):');
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);
    
    DBMS_OUTPUT.PUT_LINE(' ');
    
    -- Test pr_course_report (Positional notation)
    DBMS_OUTPUT.PUT_LINE('=== Testing pr_course_report (Computer Science) ===');
    pr_course_report('Computer Science');
    
    -- We will comment out English and NULL to avoid massive output on screen
    -- pr_course_report(p_department => 'English');
    -- pr_course_report(); 
    
    -- Rollback so we don't permanently alter GPAs
    ROLLBACK; 
END;
/