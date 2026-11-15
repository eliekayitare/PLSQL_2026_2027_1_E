--------------------------------------------------------------------------------
-- SCRIPT: 04_batch_and_reports.sql
-- PURPOSE: Creating batch processing and reporting procedures (pr_recalculate_all_gpas, pr_course_report).
-- AUTHOR: Jean D'Amour Ndagijimana (ID: 20251SEN017)
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- =============================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose: Cursor FOR loop over Active students, calls pr_recalculate_gpa.
-- =============================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (p_min_graded IN NUMBER DEFAULT 1,p_changed OUT NUMBER,p_unchanged OUT NUMBER) IS
v_old_gpa NUMBER;
v_new_gpa NUMBER;
v_graded_count NUMBER;
BEGIN
p_changed := 0;
p_unchanged := 0;

FOR r IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
SELECT COUNT(*) 
INTO v_graded_count
FROM enrollments
WHERE student_id = r.student_id
AND score IS NOT NULL;

IF v_graded_count >= p_min_graded THEN
pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);
IF v_old_gpa <> v_new_gpa THEN
p_changed := p_changed + 1;
ELSE
p_unchanged := p_unchanged + 1;
END IF;
END IF;
END LOOP;
END;
/

-- =============================================================================
-- PROCEDURE: pr_course_report
-- Purpose: Generates a course report for a department using explicit and inner cursors.
-- =============================================================================
CREATE OR REPLACE PROCEDURE pr_course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
CURSOR c_courses IS
SELECT c.course_id, c.course_code, c.course_name, c.instructor, c.department, c.max_students
FROM courses c
WHERE p_department IS NULL OR c.department = p_department
ORDER BY c.department, c.course_code;

CURSOR c_enrollments (cp_course_id NUMBER) IS
SELECT e.score, e.grade
FROM enrollments e
WHERE e.course_id = cp_course_id;

v_seats_left NUMBER;
v_graded_count NUMBER;
v_score_sum NUMBER;
v_avg_score NUMBER;
v_count_a NUMBER;
v_count_b NUMBER;
v_count_c NUMBER;
v_count_d NUMBER;
v_count_f NUMBER;
v_dept_total_courses NUMBER := 0;
v_current_dept VARCHAR2(100) := 'INITIAL';
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('                   AUCA REGISTRAR - COURSE REPORT                   ');
IF p_department IS NOT NULL THEN
DBMS_OUTPUT.PUT_LINE('Department Filter: ' || p_department);
ELSE
DBMS_OUTPUT.PUT_LINE('Department Filter: ALL DEPARTMENTS');
END IF;
DBMS_OUTPUT.PUT_LINE('====================================================================');

FOR rec_c IN c_courses LOOP
IF v_current_dept = 'INITIAL' OR v_current_dept <> rec_c.department THEN
IF v_current_dept <> 'INITIAL' THEN
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Department Total Courses: ' || v_dept_total_courses);
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
END IF;
v_current_dept := rec_c.department;
v_dept_total_courses := 0;
DBMS_OUTPUT.PUT_LINE(CHR(10) || 'DEPARTMENT: ' || UPPER(v_current_dept));
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
END IF;

v_dept_total_courses := v_dept_total_courses + 1;
v_seats_left := fn_seats_left(rec_c.course_id);
v_graded_count := 0;
v_score_sum := 0;
v_count_a := 0;
v_count_b := 0;
v_count_c := 0;
v_count_d := 0;
v_count_f := 0;

FOR rec_e IN c_enrollments(rec_c.course_id) LOOP
IF rec_e.score IS NOT NULL THEN
v_graded_count := v_graded_count + 1;
v_score_sum := v_score_sum + rec_e.score;
                
CASE 
WHEN rec_e.score >= 90 THEN v_count_a := v_count_a + 1;
WHEN rec_e.score >= 80 THEN v_count_b := v_count_b + 1;
WHEN rec_e.score >= 70 THEN v_count_c := v_count_c + 1;
WHEN rec_e.score >= 60 THEN v_count_d := v_count_d + 1;
ELSE v_count_f := v_count_f + 1;
END CASE;
END IF;
END LOOP;

IF v_graded_count > 0 THEN
v_avg_score := ROUND(v_score_sum / v_graded_count, 2);
ELSE
v_avg_score := 0;
END IF;

DBMS_OUTPUT.PUT_LINE('Course: ' || rec_c.course_code || ' - ' || rec_c.course_name);
DBMS_OUTPUT.PUT_LINE('  Instructor   : ' || NVL(rec_c.instructor, 'TBA'));
DBMS_OUTPUT.PUT_LINE('  Seats Left   : ' || v_seats_left || ' / Max: ' || rec_c.max_students);
DBMS_OUTPUT.PUT_LINE('  Graded Count : ' || v_graded_count || ' | Avg Score: ' || v_avg_score);
DBMS_OUTPUT.PUT_LINE('  Grades (A: ' || v_count_a || ', B: ' || v_count_b || ', C: ' || v_count_c || ', D: ' || v_count_d || ', F: ' || v_count_f || ')');
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
END LOOP;

IF v_current_dept <> 'INITIAL' THEN
DBMS_OUTPUT.PUT_LINE('Department Total Courses: ' || v_dept_total_courses);
DBMS_OUTPUT.PUT_LINE('====================================================================');
END IF;
END;
/