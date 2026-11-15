-- =========================================================================
-- SCRIPT: 04_batch_and_reports.sql
-- Phase 3: Batch Processing and Reports
-- Author: Patrick | ID: 20251SEN018
-- =========================================================================

-- =========================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : Batch recalculates GPAs for active students meeting min graded courses
-- Params   : p_min_graded IN, p_changed OUT, p_unchanged OUT
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (p_min_graded IN  NUMBER DEFAULT 1,p_changed OUT NUMBER,p_unchanged  OUT NUMBER) IS
CURSOR c_students IS
SELECT student_id, gpa FROM students WHERE status = 'Active' AND (SELECT COUNT(*) FROM enrollments WHERE student_id = students.student_id AND score IS NOT NULL) >= p_min_graded;
v_old_gpa students.gpa%TYPE;
v_new_gpa students.gpa%TYPE;
BEGIN
p_changed := 0;
p_unchanged := 0;
FOR r IN c_students LOOP
pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);
IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
p_changed := p_changed + 1;
ELSE 
p_unchanged := p_unchanged + 1;
END IF;
END LOOP;
END ;
/
-- =========================================================================
-- PROCEDURE: pr_course_report
-- Purpose  : Prints detailed course report and grade distribution for a department
-- Params   : p_department IN VARCHAR2 DEFAULT NULL
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor, max_students, department FROM courses WHERE p_department IS NULL OR department = p_department ORDER BY department, course_code;
CURSOR c_enrollments (p_c_id NUMBER) IS
SELECT score, grade FROM enrollments WHERE course_id = p_c_id;
v_course_cnt   NUMBER := 0;
v_dept_header  VARCHAR2(50) := 'ALL DEPARTMENTS';
BEGIN
IF p_department IS NOT NULL THEN
v_dept_header := UPPER(p_department);
END IF;
DBMS_OUTPUT.PUT_LINE('================================================================');
DBMS_OUTPUT.PUT_LINE('COURSE PERFORMANCE REPORT: ' || v_dept_header);
DBMS_OUTPUT.PUT_LINE('================================================================');
FOR crs IN c_courses LOOP
v_course_cnt := v_course_cnt + 1;
DECLARE
v_graded_count NUMBER := 0;
v_sum_score    NUMBER := 0;
v_avg_score    NUMBER := 0;
v_cnt_a        NUMBER := 0;
v_cnt_b        NUMBER := 0;
v_cnt_c        NUMBER := 0;
v_cnt_d        NUMBER := 0;
v_cnt_f        NUMBER := 0;
v_seats_left   NUMBER;
BEGIN
v_seats_left := fn_seats_left(crs.course_id);
FOR enr IN c_enrollments(crs.course_id) LOOP
IF enr.score IS NOT NULL THEN
v_graded_count := v_graded_count + 1;
v_sum_score := v_sum_score + enr.score;
IF enr.grade = 'A' THEN v_cnt_a := v_cnt_a + 1;
ELSIF enr.grade = 'B' THEN v_cnt_b := v_cnt_b + 1;
ELSIF enr.grade = 'C' THEN v_cnt_c := v_cnt_c + 1;ELSIF enr.grade = 'D' THEN v_cnt_d := v_cnt_d + 1;
ELSIF enr.grade = 'F' THEN v_cnt_f := v_cnt_f + 1;
END IF;
END IF;
END LOOP;
IF v_graded_count > 0 THEN
v_avg_score := ROUND(v_sum_score / v_graded_count, 2);
END IF;

DBMS_OUTPUT.PUT_LINE('Course     : ' || crs.course_code || ' - ' || crs.course_name);
DBMS_OUTPUT.PUT_LINE('Instructor : ' || crs.instructor || ' | Dept: ' || crs.department);
DBMS_OUTPUT.PUT_LINE('Seats Left : ' || v_seats_left || ' / ' || crs.max_students || ' max');
DBMS_OUTPUT.PUT_LINE('Graded     : ' || v_graded_count || ' students | Avg Score: ' || NVL(TO_CHAR(v_avg_score), 'N/A'));
DBMS_OUTPUT.PUT_LINE('Grades     : A(' || v_cnt_a || ') B(' || v_cnt_b || ') C(' || v_cnt_c || ') D(' || v_cnt_d || ') F(' || v_cnt_f || ')');
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');
END;
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total Courses Reported in ' || v_dept_header || ': ' || v_course_cnt);
DBMS_OUTPUT.PUT_LINE('================================================================' || CHR(10));
END;
/