--------------------------------------------------------------------------------
-- SCRIPT: 05_report_pkg.sql
-- PURPOSE: Phase 4 - Reporting package specification and body (tuition, transcript, course report).
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE report_pkg AS
FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
PROCEDURE student_transcript(p_student_id IN NUMBER);
PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
BEGIN
RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
END tuition_for_credits;

FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
v_total_credits NUMBER := 0;
BEGIN
SELECT NVL(SUM(c.credits), 0) INTO v_total_credits FROM enrollments e JOIN courses c ON e.course_id = c.course_id WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;
RETURN tuition_for_credits(v_total_credits);
END tuition_for_student;

PROCEDURE student_transcript(p_student_id IN NUMBER) IS
v_name VARCHAR2(100);
v_gpa students.gpa%TYPE;
v_tot_cr NUMBER := 0;
BEGIN
v_name := reg_util_pkg.student_name(p_student_id);
SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('                   ACADEMIC TRANSCRIPT                              ');
DBMS_OUTPUT.PUT_LINE('Student : ' || v_name || ' (ID: ' || p_student_id || ')');
DBMS_OUTPUT.PUT_LINE('Current GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A'));
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE(RPAD('Course Code', 12) || RPAD('Course Name', 30) || RPAD('Credits', 10) || RPAD('Score', 10) || RPAD('Grade', 6));
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.grade, e.status FROM enrollments e
JOIN courses c ON e.course_id = c.course_id WHERE e.student_id = p_student_id ORDER BY c.course_code) LOOP
IF r.status = reg_constants_pkg.c_status_active THEN
v_tot_cr := v_tot_cr + NVL(r.credits, 0);
END IF;
DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 12) ||RPAD(SUBSTR(r.course_name, 1, 28), 30) ||RPAD(NVL(TO_CHAR(r.credits), '0'), 10) ||RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 10) ||RPAD(NVL(r.grade, '-'), 6));
END LOOP;
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total Active Credits : ' || v_tot_cr);
DBMS_OUTPUT.PUT_LINE('Total Tuition Due    : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
DBMS_OUTPUT.PUT_LINE('====================================================================');
END student_transcript;

PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor, department, max_students FROM courses WHERE p_department IS NULL OR department = p_department ORDER BY department, course_code;

CURSOR c_enrollments(cp_course_id NUMBER) IS
SELECT score FROM enrollments WHERE course_id = cp_course_id;

v_seats NUMBER;
v_graded NUMBER;
v_sum NUMBER;
v_avg NUMBER;
v_a NUMBER;
v_b NUMBER;
v_c NUMBER;
v_d NUMBER;
v_f NUMBER;
v_ungraded NUMBER;
v_curr_dept VARCHAR2(100) := 'INITIAL';
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('                  AUCA REGISTRAR - COURSE REPORT                    ');
DBMS_OUTPUT.PUT_LINE('Department Filter: ' || NVL(p_department, 'ALL DEPARTMENTS'));
DBMS_OUTPUT.PUT_LINE('====================================================================');

FOR rc IN c_courses LOOP
IF v_curr_dept <> rc.department THEN
v_curr_dept := rc.department;
DBMS_OUTPUT.PUT_LINE(CHR(10) || 'DEPARTMENT: ' || UPPER(v_curr_dept));
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
END IF;

v_seats := reg_util_pkg.seats_left(rc.course_id);
v_graded := 0; v_sum := 0; v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

FOR re IN c_enrollments(rc.course_id) LOOP
IF re.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_sum := v_sum + re.score;
CASE reg_util_pkg.letter_grade(re.score)
WHEN 'A' THEN v_a := v_a + 1;
WHEN 'B' THEN v_b := v_b + 1;
WHEN 'C' THEN v_c := v_c + 1;
WHEN 'D' THEN v_d := v_d + 1;
ELSE v_f := v_f + 1;
END CASE;
ELSE
v_ungraded := v_ungraded + 1;
END IF;
END LOOP;

IF v_graded > 0 THEN
v_avg := ROUND(v_sum / v_graded, 2);
ELSE
v_avg := 0;
END IF;

DBMS_OUTPUT.PUT_LINE('Course: ' || rc.course_code || ' - ' || rc.course_name);
DBMS_OUTPUT.PUT_LINE('  Instructor   : ' || NVL(rc.instructor, 'TBA'));
DBMS_OUTPUT.PUT_LINE('  Seats Left   : ' || v_seats || ' / Max: ' || rc.max_students);DBMS_OUTPUT.PUT_LINE('  Graded Count : ' || v_graded || ' | Avg Score: ' || v_avg || ' | Ungraded: ' || v_ungraded);
DBMS_OUTPUT.PUT_LINE('  Grades (A: ' || v_a || ', B: ' || v_b || ', C: ' || v_c || ', D: ' || v_d || ', F: ' || v_f || ')');
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
END LOOP;
END course_report;

END report_pkg;
/