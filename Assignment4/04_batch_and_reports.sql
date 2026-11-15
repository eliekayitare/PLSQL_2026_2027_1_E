-- =========================================================
-- PROCEDURE: 3.1 (pr_recalculate_all_gpas)
-- Purpose : Batch recalculates GPAs for active students meeting minimum graded courses threshold
-- Params  : p_min_graded IN NUMBER DEFAULT 1, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Rules   : R7, R8
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    CURSOR c_students IS
        SELECT s.student_id, s.gpa
        FROM students s
        WHERE s.status = 'Active'
          AND (SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NOT NULL) >= p_min_graded;
          
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r IN c_students LOOP
        v_old_gpa := r.gpa;
        pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);
        
        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP; -- FIXED: Changed from LOOP; to END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('GPA Batch Update Completed. Changed: ' || p_changed || ', Unchanged: ' || p_unchanged);
END pr_recalculate_all_gpas;
/
-- =========================================================
-- PROCEDURE: 3.2 (pr_course_report)
-- Purpose : Generates detailed course enrollment & grade reports per department using explicit cursors
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : None
-- Author  : IZERE UMWALI CHRISTA | ID: 28285
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    -- Outer explicit cursor for courses (filtered by department if provided)
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students, department
        FROM courses
        WHERE p_department IS NULL OR department = p_department;
        
    -- Inner parameterized explicit cursor for enrollments in a given course
    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT student_id, score, grade, status
        FROM enrollments
        WHERE course_id = cp_course_id;
        
    r_course      c_courses%ROWTYPE;
    r_enroll      c_enrollments%ROWTYPE;
    
    v_seats_left  NUMBER;
    v_graded_cnt  NUMBER;
    v_total_score NUMBER;
    v_avg_score   NUMBER;
    
    v_count_a     NUMBER;
    v_count_b     NUMBER;
    v_count_c     NUMBER;
    v_count_d     NUMBER;
    v_count_f     NUMBER;
    
    v_dept_courses NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    DBMS_OUTPUT.PUT_LINE('          AUCA REGISTRAR - COURSE REPORT            ');
    DBMS_OUTPUT.PUT_LINE('          Department Filter: ' || NVL(p_department, 'ALL'));
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    
    v_dept_courses := 0;
    
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO r_course;
        EXIT WHEN c_courses%NOTFOUND;
        
        v_dept_courses := v_dept_courses + 1;
        v_seats_left := fn_seats_left(r_course.course_id);
        
        -- Reset counters for this course
        v_graded_cnt := 0;
        v_total_score := 0;
        v_count_a := 0; v_count_b := 0; v_count_c := 0; v_count_d := 0; v_count_f := 0;
        
        -- Open inner cursor
        OPEN c_enrollments(r_course.course_id);
        LOOP
            FETCH c_enrollments INTO r_enroll;
            EXIT WHEN c_enrollments%NOTFOUND;
            
            IF r_enroll.score IS NOT NULL THEN
                v_graded_cnt := v_graded_cnt + 1;
                v_total_score := v_total_score + r_enroll.score;
                
                -- CASE logic for grade distribution
                CASE 
                    WHEN r_enroll.grade = 'A' THEN v_count_a := v_count_a + 1;
                    WHEN r_enroll.grade = 'B' THEN v_count_b := v_count_b + 1;
                    WHEN r_enroll.grade = 'C' THEN v_count_c := v_count_c + 1;
                    WHEN r_enroll.grade = 'D' THEN v_count_d := v_count_d + 1;
                    WHEN r_enroll.grade = 'F' THEN v_count_f := v_count_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;
        CLOSE c_enrollments;
        
        IF v_graded_cnt > 0 THEN
            v_avg_score := ROUND(v_total_score / v_graded_cnt, 2);
        ELSE
            v_avg_score := 0;
        END IF;
        
        -- Print Course Summary
        DBMS_OUTPUT.PUT_LINE('Course: ' || r_course.course_code || ' - ' || r_course.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor : ' || r_course.instructor);
        DBMS_OUTPUT.PUT_LINE('  Seats Left : ' || v_seats_left || ' / ' || r_course.max_students);
        DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded_cnt || ' | Avg Score: ' || v_avg_score);
        DBMS_OUTPUT.PUT_LINE('  Grades     : A:' || v_count_a || ' | B:' || v_count_b || ' | C:' || v_count_c || ' | D:' || v_count_d || ' | F:' || v_count_f);
        DBMS_OUTPUT.PUT_LINE('-----------------------------------------------------');
    END LOOP;
    CLOSE c_courses;
    
    DBMS_OUTPUT.PUT_LINE('Department Total Courses Processed: ' || v_dept_courses);
    DBMS_OUTPUT.PUT_LINE('=====================================================');
END pr_course_report;
/

--Test Execution Block for Phase 3:
SET SERVEROUTPUT ON;

-- =========================================================
-- 1. Test Procedure 3.1: pr_recalculate_all_gpas
-- =========================================================
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  -- Test 1: Using default parameter (p_min_graded => 1 implicitly)
  DBMS_OUTPUT.PUT_LINE('--- Test 3.1A: Default Parameter (min_graded = 1) ---');
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  
  -- Test 2: Using named notation with strict threshold (p_min_graded => 3)
  DBMS_OUTPUT.PUT_LINE('--- Test 3.1B: Named Notation (p_min_graded => 3) ---');
  pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
END;
/

-- =========================================================
-- 2. Test Procedure 3.2: pr_course_report
-- =========================================================

-- Test 1: Positional notation for 'Computer Science'
EXEC pr_course_report('Computer Science');

-- Test 2: Named notation for 'English'
EXEC pr_course_report(p_department => 'English');

-- Test 3: No argument (Defaults to NULL / All departments)
EXEC pr_course_report;