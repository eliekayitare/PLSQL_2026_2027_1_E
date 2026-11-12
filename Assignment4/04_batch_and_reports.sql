-- ========================================================
-- SCRIPT : 04_batch_and_reports.sql
-- PURPOSE: Create batch processing and reporting procedures with headers
-- AUTHOR : Shema Cedric | ID: 29545
-- ========================================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ========================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Batch recalculates GPAs for all active students meeting minimum graded criteria
-- Params  : p_min_graded IN NUMBER DEFAULT 1, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Rules   : R7
-- ========================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_graded_cnt NUMBER;
    v_old_gpa    NUMBER;
    v_new_gpa    NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r_s IN (
        SELECT student_id 
        FROM students 
        WHERE status = 'Active'
    ) LOOP
        SELECT COUNT(*) 
        INTO v_graded_cnt
        FROM enrollments
        WHERE student_id = r_s.student_id 
          AND score IS NOT NULL;

        IF v_graded_cnt >= p_min_graded THEN
            pr_recalculate_gpa(r_s.student_id, v_old_gpa, v_new_gpa);

            IF v_old_gpa IS NOT NULL AND v_new_gpa IS NOT NULL AND v_old_gpa != v_new_gpa THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ========================================================
-- PROCEDURE: pr_course_report
-- Purpose : Generates a comprehensive performance report for courses filtered by department
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : Reporting standards
-- ========================================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students, department
        FROM courses
        WHERE p_department IS NULL OR department = p_department;

    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = cp_course_id;

    r_course     c_courses%ROWTYPE;
    v_seats      NUMBER;
    v_graded_cnt NUMBER;
    v_total_score NUMBER;
    v_avg_score  NUMBER;
    v_count_a    NUMBER;
    v_count_b    NUMBER;
    v_count_c    NUMBER;
    v_count_d    NUMBER;
    v_count_f    NUMBER;
    v_dept_total NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 80, '='));
    DBMS_OUTPUT.PUT_LINE('AUCA REGISTRAR - COURSE PERFORMANCE REPORT');
    IF p_department IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ALL DEPARTMENTS');
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 80, '='));

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO r_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_seats := fn_seats_left(r_course.course_id);
        v_graded_cnt := 0;
        v_total_score := 0;
        v_count_a := 0; v_count_b := 0; v_count_c := 0; v_count_d := 0; v_count_f := 0;

        FOR r_e IN c_enrollments(r_course.course_id) LOOP
            IF r_e.score IS NOT NULL THEN
                v_graded_cnt := v_graded_cnt + 1;
                v_total_score := v_total_score + r_e.score;
                
                CASE r_e.grade
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    WHEN 'F' THEN v_count_f := v_count_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        IF v_graded_cnt > 0 THEN
            v_avg_score := ROUND(v_total_score / v_graded_cnt, 1);
        ELSE
            v_avg_score := 0;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Course     : ' || r_course.course_code || ' - ' || r_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor : ' || r_course.instructor || ' | Seats Left: ' || v_seats || ' | Graded: ' || v_graded_cnt || ' | Avg Score: ' || v_avg_score);
        DBMS_OUTPUT.PUT_LINE('Grades     -> A: ' || v_count_a || ', B: ' || v_count_b || ', C: ' || v_count_c || ', D: ' || v_count_d || ', F: ' || v_count_f);
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 80, '-'));
        
        v_dept_total := v_dept_total + 1;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('Total Courses Reported: ' || v_dept_total);
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 80, '='));
END pr_course_report;
/

-- ========================================================
-- EXECUTION BLOCK (To generate the console outputs)
-- ========================================================
DECLARE
    v_changed    NUMBER;
    v_unchanged  NUMBER;
BEGIN
    -- Test batch GPA recalculations
    pr_recalculate_all_gpas(1, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default Batch GPA - Changed: ' || v_changed || ', Unchanged: ' || v_unchanged);

    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named Notation Batch GPA - Changed: ' || v_changed || ', Unchanged: ' || v_unchanged);

    -- Test course reports as required by Phase 3 instructions
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report();
END;
/