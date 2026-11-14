-- Query: 04_batch_and_reports.sql
--This Query will: Batch GPA recalculation and course report generation with cursors
-- 3.1 pr_recalculate_all_gpas
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old NUMBER;
    v_new NUMBER;
    v_graded_count NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;
    FOR r IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
        SELECT COUNT(*) INTO v_graded_count 
        FROM enrollments 
        WHERE student_id = r.student_id AND score IS NOT NULL;
        
        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r.student_id, v_old, v_new);
            IF v_old <> v_new THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;

/
-- 3.2 pr_course_report (Corrected for DEPARTMENT column)
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE p_department IS NULL OR department = p_department;
        
    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT score FROM enrollments WHERE course_id = cp_course_id;
        
    v_seats     NUMBER;
    v_graded    NUMBER;
    v_total_scr NUMBER;
    v_avg_scr   NUMBER;
    v_a         NUMBER;
    v_b         NUMBER;
    v_c         NUMBER;
    v_d         NUMBER;
    v_f         NUMBER;
    v_dept_tot  NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('Code', 10) || RPAD('Course Name', 25) || RPAD('Instructor', 18) || RPAD('Seats', 8) || RPAD('Graded', 8) || RPAD('Avg Score', 10));
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 85, '-'));
    
    FOR crs IN c_courses LOOP
        v_seats := fn_seats_left(crs.course_id);
        v_graded := 0;
        v_total_scr := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
        
        FOR enr IN c_enrollments(crs.course_id) LOOP
            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_scr := v_total_scr + enr.score;
                
                IF enr.score >= 90 THEN v_a := v_a + 1;
                ELSIF enr.score >= 80 THEN v_b := v_b + 1;
                ELSIF enr.score >= 70 THEN v_c := v_c + 1;
                ELSIF enr.score >= 60 THEN v_d := v_d + 1;
                ELSE v_f := v_f + 1;
                END IF;
            END IF;
        END LOOP;
        
        IF v_graded > 0 THEN
            v_avg_scr := ROUND(v_total_scr / v_graded, 2);
        ELSE
            v_avg_scr := 0;
        END IF;
        
        v_dept_tot := v_dept_tot + 1;
        
        DBMS_OUTPUT.PUT_LINE(
            RPAD(crs.course_code, 10) || 
            RPAD(crs.course_name, 25) || 
            RPAD(NVL(crs.instructor, 'TBA'), 18) || 
            RPAD(TO_CHAR(v_seats), 8) || 
            RPAD(TO_CHAR(v_graded), 8) || 
            RPAD(TO_CHAR(v_avg_scr), 10)
        );
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 85, '-'));
    DBMS_OUTPUT.PUT_LINE('Department Total Courses: ' || v_dept_tot);
END pr_course_report;
/



SET SERVEROUTPUT ON SIZE UNLIMITED;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- ALL COURSES REPORT ---');
    pr_course_report(NULL);
END;
/



