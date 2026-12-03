--------------------------------------------------------------------------------
-- SCRIPT: 05_report_pkg_audit.sql
-- PURPOSE: Phase 4 - Add audit_report procedure to Assignment 5 report_pkg.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE report_pkg AS
PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
CURSOR c_courses IS
SELECT c.course_id, c.course_code, c.course_name, c.instructor, c.department, c.max_students FROM courses c WHERE p_department IS NULL OR c.department = p_department ORDER BY c.department, c.course_code;
v_active NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('=== AUCA COURSE REPORT ===');
FOR r IN c_courses LOOP
SELECT COUNT(*) INTO v_active FROM enrollments WHERE course_id = r.course_id AND status = 'Active';
DBMS_OUTPUT.PUT_LINE(r.course_code || ' - ' || r.course_name || ' | Active: ' || v_active || '/' || r.max_students);
END LOOP;
END course_report;

PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
CURSOR c_distinct_enrollments IS
SELECT DISTINCT ea.enrollment_id,NVL(s.first_name || ' ' || s.last_name, 'Deleted/Unknown Student') AS student_name,NVL(c.course_code, 'Unknown Course') AS course_code
FROM enrollment_audit ea LEFT JOIN students s ON ea.student_id = s.student_id LEFT JOIN courses c  ON ea.course_id = c.course_id WHERE ea.changed_at >= p_since ORDER BY ea.enrollment_id;

CURSOR c_audit_details(p_enrollment_id NUMBER) IS
SELECT action, old_status, new_status, old_score, new_score,old_grade, new_grade, changed_by, changed_at FROM enrollment_audit WHERE enrollment_id = p_enrollment_id
AND changed_at >= p_since ORDER BY audit_id ASC;

v_rec c_distinct_enrollments%ROWTYPE;
v_ins_cnt NUMBER := 0;
v_upd_cnt NUMBER := 0;
v_del_cnt NUMBER := 0;
v_changes VARCHAR2(500);
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('                  AUCA ENROLLMENT AUDIT REPORT                      ');
DBMS_OUTPUT.PUT_LINE('Since: ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
DBMS_OUTPUT.PUT_LINE('====================================================================');

OPEN c_distinct_enrollments;
LOOP
FETCH c_distinct_enrollments INTO v_rec;
EXIT WHEN c_distinct_enrollments%NOTFOUND;
DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_rec.enrollment_id || '  ' || v_rec.student_name || ' | ' || v_rec.course_code);

FOR d IN c_audit_details(v_rec.enrollment_id) LOOP
CASE d.action
WHEN 'I' THEN v_ins_cnt := v_ins_cnt + 1;
WHEN 'U' THEN v_upd_cnt := v_upd_cnt + 1;
WHEN 'D' THEN v_del_cnt := v_del_cnt + 1;
END CASE;

v_changes := '';
IF NVL(d.old_status, 'NULL') <> NVL(d.new_status, 'NULL') THEN
v_changes := v_changes || 'status ' || NVL(d.old_status, 'NULL') || ' -> ' || NVL(d.new_status, 'NULL') || ' ';
END IF;
IF NVL(d.old_score, -1) <> NVL(d.new_score, -1) OR d.action = 'U' THEN
v_changes := v_changes || 'score ' || NVL(TO_CHAR(d.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(d.new_score), 'NULL') || ' ';
END IF;
IF NVL(d.old_grade, 'NULL') <> NVL(d.new_grade, 'NULL') THEN
v_changes := v_changes || 'grade ' || NVL(d.old_grade, 'NULL') || ' -> ' || NVL(d.new_grade, 'NULL') || ' ';
END IF;

DBMS_OUTPUT.PUT_LINE('  ' || d.action || '  ' || TRIM(v_changes) ||' | by ' || d.changed_by || ' at ' || TO_CHAR(d.changed_at, 'HH24:MI:SS'));
END LOOP;
END LOOP;
CLOSE c_distinct_enrollments;

DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Summary -> Inserts: ' || v_ins_cnt || ' | Updates: ' || v_upd_cnt || ' | Deletes: ' || v_del_cnt);
DBMS_OUTPUT.PUT_LINE('====================================================================');
END audit_report;

END report_pkg;
/