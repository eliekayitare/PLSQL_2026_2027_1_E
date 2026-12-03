-- =========================================================================
-- SCRIPT: 05_report_pkg_audit.sql
-- Phase 4: Audit Report Added to report_pkg
-- Author: Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

CREATE OR REPLACE PACKAGE report_pkg IS
FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
PROCEDURE student_transcript(p_student_id IN NUMBER);
PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
BEGIN
RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
END tuition_for_credits;

FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
v_total_credits NUMBER;
BEGIN
SELECT NVL(SUM(c.credits), 0)INTO v_total_credits FROM enrollments e JOIN courses c ON e.course_id = c.course_id WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;
RETURN tuition_for_credits(v_total_credits);
END tuition_for_student;
PROCEDURE student_transcript(p_student_id IN NUMBER) IS
v_gpa students.gpa%TYPE;
v_total_credits NUMBER := 0;
BEGIN
SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
DBMS_OUTPUT.PUT_LINE('=================================================================');
DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id) || ' (ID: ' || p_student_id || ')');
DBMS_OUTPUT.PUT_LINE('=================================================================');

FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.grade, e.status FROM enrollments e JOIN courses c ON e.course_id = c.course_id WHERE e.student_id = p_student_id ORDER BY c.course_code) LOOP
IF r.status = reg_constants_pkg.c_status_active THEN
v_total_credits := v_total_credits + r.credits;
END IF;

DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 8) || ' | ' ||RPAD(r.course_name, 30) || ' | Cr: ' || r.credits || ' | ' ||CASE WHEN r.score IS NULL THEN 'Not graded' ELSE TO_CHAR(r.score, '990.0') || ' (' || r.grade || ')' END);
END LOOP;

DBMS_OUTPUT.PUT_LINE('-----------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Current GPA   : ' || TO_CHAR(v_gpa, '0.00'));
DBMS_OUTPUT.PUT_LINE('Active Credits: ' || v_total_credits);
DBMS_OUTPUT.PUT_LINE('Total Tuition : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
DBMS_OUTPUT.PUT_LINE('=================================================================');
EXCEPTION
WHEN NO_DATA_FOUND THEN
DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
END student_transcript;

PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
CURSOR c_courses IS
SELECT course_id, course_code, course_name, department, max_students FROM courses WHERE p_department IS NULL OR UPPER(department) = UPPER(TRIM(p_department)) ORDER BY department, course_code;

CURSOR c_enrollments(p_c_id NUMBER) IS 
SELECT score FROM enrollments WHERE course_id = p_c_id;

v_crs c_courses%ROWTYPE;
v_grade VARCHAR2(2);
v_cnt_a NUMBER;
v_cnt_b NUMBER;
v_cnt_c NUMBER;
v_cnt_d NUMBER;
v_cnt_f NUMBER;
v_ungraded NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('=================================================================');
DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(UPPER(p_department), 'ALL DEPARTMENTS'));
DBMS_OUTPUT.PUT_LINE('=================================================================');

OPEN c_courses;
LOOP
FETCH c_courses INTO v_crs;
EXIT WHEN c_courses%NOTFOUND;

v_cnt_a := 0;
v_cnt_b := 0;
v_cnt_c := 0;
v_cnt_d := 0;
v_cnt_f := 0;
v_ungraded := 0;

FOR enr IN c_enrollments(v_crs.course_id) LOOP
v_grade := reg_util_pkg.letter_grade(enr.score);
IF v_grade IS NULL THEN
v_ungraded := v_ungraded + 1;
ELSIF v_grade = 'A' THEN v_cnt_a := v_cnt_a + 1;
ELSIF v_grade = 'B' THEN v_cnt_b := v_cnt_b + 1;
ELSIF v_grade = 'C' THEN v_cnt_c := v_cnt_c + 1;
ELSIF v_grade = 'D' THEN v_cnt_d := v_cnt_d + 1;
ELSE v_cnt_f := v_cnt_f + 1;
END IF;
END LOOP;

DBMS_OUTPUT.PUT_LINE(RPAD(v_crs.course_code, 8) || ' | Seats Left: ' || LPAD(reg_util_pkg.seats_left(v_crs.course_id), 2) ||' | A:' || v_cnt_a || ' B:' || v_cnt_b || ' C:' || v_cnt_c ||' D:' || v_cnt_d || ' F:' || v_cnt_f || ' | Ungraded:' || v_ungraded);
END LOOP;
CLOSE c_courses;
DBMS_OUTPUT.PUT_LINE('=================================================================');
EXCEPTION
WHEN OTHERS THEN
IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
RAISE;
END course_report;

-- Purpose: Audit report using explicit outer cursor over distinct enrollments with audit logs
PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
CURSOR c_audited_enr IS
SELECT DISTINCT a.enrollment_id, s.first_name || ' ' || s.last_name AS student_name, c.course_code FROM enrollment_audit a
JOIN enrollments e ON a.enrollment_id = e.enrollment_idJOIN students s ON e.student_id = s.student_id JOIN courses c ON e.course_id = c.course_id WHERE a.changed_at >= p_since ORDER BY a.enrollment_id;

CURSOR c_audit_rows(p_enr_id NUMBER) IS
action, old_status, new_status, old_score, new_score, old_grade, new_grade, changed_by, changed_at
FROM enrollment_audit WHERE enrollment_id = p_enr_id AND changed_at >= p_since ORDER BY changed_at;

v_enr_id NUMBER;
v_sname VARCHAR2(100);
v_ccode VARCHAR2(20);
v_ins_cnt NUMBER := 0;
v_upd_cnt NUMBER := 0;
v_del_cnt NUMBER := 0;
v_detail VARCHAR2(500);
BEGIN
DBMS_OUTPUT.PUT_LINE('=================================================================');
DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT (Since: ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ')');
DBMS_OUTPUT.PUT_LINE('=================================================================');

OPEN c_audited_enr;
LOOP
FETCH c_audited_enr INTO v_enr_id, v_sname, v_ccode;
EXIT WHEN c_audited_enr%NOTFOUND;

DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_id || ' ' || v_sname || ' | ' || v_ccode);

FOR r IN c_audit_rows(v_enr_id) LOOP
IF r.action = 'T' THEN v_ins_cnt := v_ins_cnt + 1;
ELSIF r.action = 'U' THEN v_upd_cnt := v_upd_cnt + 1;
ELSIF r.action = 'D' THEN v_del_cnt := v_del_cnt + 1;
END IF;

v_detail := CASE r.action
WHEN 'T' THEN 'INSERT status ' || r.new_status || ' score ' || NVL(TO_CHAR(r.new_score), 'NULL')
WHEN 'U' THEN 'U score ' || NVL(TO_CHAR(r.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(r.new_score), 'NULL') ||' grade ' || NVL(r.old_grade, 'NULL') || ' -> ' || NVL(r.new_grade, 'NULL')
WHEN 'D' THEN 'DELETE status ' || NVL(r.old_status, 'NULL')
ELSE ''
END;

DBMS_OUTPUT.PUT_LINE('  [' || r.action || '] ' || v_detail || ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));
END LOOP;
END LOOP;
CLOSE c_audited_enr;

DBMS_OUTPUT.PUT_LINE('-----------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Summary: Inserts = ' || v_ins_cnt || ', Updates = ' || v_upd_cnt || ', Deletes = ' || v_del_cnt);
DBMS_OUTPUT.PUT_LINE('=================================================================');
EXCEPTION
WHEN OTHERS THEN
IF c_audited_enr%ISOPEN THEN CLOSE c_audited_enr; END IF;
RAISE;
END audit_report;

END report_pkg;
/