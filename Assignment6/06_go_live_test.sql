-- =========================================================================
-- SCRIPT: 06_go_live_test.sql
-- Phase 5.1: Go-Live Integration Test (Tests G1 to G18 via Plain SQL)
-- Author: Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
v_timestamp TIMESTAMP := SYSTIMESTAMP;
v_new_enr_id NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('=== STARTING GO-LIVE INTEGRATION TEST ===' || CHR(10));
 -- G1: Fix grade mismatches with plain UPDATE
BEGIN
UPDATE enrollments SET score = score WHERE score IS NOT NULL;
DBMS_OUTPUT.PUT_LINE('G1 : PASS (' || SQL%ROWCOUNT || ' rows updated)');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('G1 : FAIL - ' || SQLERRM);
END;

-- G2: INSERT valid student with unformatted name/email
BEGIN
INSERT INTO students (student_id, first_name, last_name, email) VALUES (9001, 'jane', 'DOE', 'Jane.Doe@Email.com');
DBMS_OUTPUT.PUT_LINE('G2 : PASS');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('G2 : FAIL - ' || SQLERRM);
END;
-- G3: INSERT student with invalid email format
BEGIN
INSERT INTO students (student_id, first_name, last_name, email) VALUES (9002, 'John', 'Smith', 'jane.doe-at-email');
DBMS_OUTPUT.PUT_LINE('G3 : FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
DBMS_OUTPUT.PUT_LINE('G3 : PASS (Caught expected -20101)');
ELSE
DBMS_OUTPUT.PUT_LINE('G3 : FAIL - ' || SQLERRM);
END IF;
END;
-- G4: UPDATE student status to invalid value ('Expelled')
BEGIN
UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
DBMS_OUTPUT.PUT_LINE('G4 : FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
DBMS_OUTPUT.PUT_LINE('G4 : PASS (Caught expected -20101)');
ELSE
DBMS_OUTPUT.PUT_LINE('G4 : FAIL - ' || SQLERRM);
END IF;
END;
-- G5: INSERT enrollment (student 1010, course 103, no date/status)
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollment_seq.NEXTVAL, 1010, 103);
SELECT MAX(enrollment_id) INTO v_new_enr_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
DBMS_OUTPUT.PUT_LINE('G5 : PASS (Enrollment ID assigned: ' || v_new_enr_id || ')');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('G5 : FAIL - ' || SQLERRM);
END;
-- G6: INSERT enrollment for 500-level course with GPA < 3.0 (student 1016, course CS501 -> course_id 110)
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollment_seq.NEXTVAL, 1016, 110);
DBMS_OUTPUT.PUT_LINE('G6 : FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
DBMS_OUTPUT.PUT_LINE('G6 : PASS (Caught expected -20109)');
ELSE
DBMS_OUTPUT.PUT_LINE('G6 : FAIL - ' || SQLERRM);
END IF;
END;
-- G7: UPDATE student 1049 status to 'Suspended' (Tests cascade R8)
BEGIN
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
DBMS_OUTPUT.PUT_LINE('G7 : PASS');
EXCEPTION
 WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('G7 : FAIL - ' || SQLERRM);
END;
-- G8: INSERT enrollment for suspended student 1049
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollment_seq.NEXTVAL, 1049, 105);
DBMS_OUTPUT.PUT_LINE('G8 : FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
DBMS_OUTPUT.PUT_LINE('G8 : PASS (Caught expected -20102)');
ELSE
DBMS_OUTPUT.PUT_LINE('G8 : FAIL - ' || SQLERRM);
END IF;
END;
-- G9: UPDATE course 115 max_students to 3 (allowed if active enrollments <= 3)
BEGIN
UPDATE courses SET max_students = 3 WHERE course_id = 115;
DBMS_OUTPUT.PUT_LINE('G9 : PASS');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('G9 : FAIL - ' || SQLERRM);
END;
-- G10: INSERT enrollment exceeding course 115 capacity (course full -> R4 statement trigger)
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollment_seq.NEXTVAL, 1020, 115);
DBMS_OUTPUT.PUT_LINE('G10: FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_course_full THEN
DBMS_OUTPUT.PUT_LINE('G10: PASS (Caught expected -20103)');
ELSE
DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
 END IF;
END;
-- G11: UPDATE course 115 max_students below active count
BEGIN
UPDATE courses SET max_students = 2 WHERE course_id = 115;
DBMS_OUTPUT.PUT_LINE('G11: FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
DBMS_OUTPUT.PUT_LINE('G11: PASS (Caught expected -20107)');
ELSE
DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
END IF;
END;
 -- G12: UPDATE score for G5 enrollment to 87.3
 BEGIN
UPDATE enrollments SET score = 87.3 WHERE student_id = 1010 AND course_id = 103 AND score IS NULL;
DBMS_OUTPUT.PUT_LINE('G12: PASS');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
END;
-- G13: UPDATE score to invalid value (105)
BEGIN
UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
DBMS_OUTPUT.PUT_LINE('G13: FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
DBMS_OUTPUT.PUT_LINE('G13: PASS (Caught expected -20104)');
ELSE
DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
END IF;
END;
-- G14: UPDATE grade directly without score change
BEGIN
UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
DBMS_OUTPUT.PUT_LINE('G14: FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
DBMS_OUTPUT.PUT_LINE('G14: PASS (Caught expected -20105)');
ELSE
DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
 END IF;
END;
-- G15: DELETE course 101 (in use)
BEGIN
DELETE FROM courses WHERE course_id = 101;
DBMS_OUTPUT.PUT_LINE('G15: FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
DBMS_OUTPUT.PUT_LINE('G15: PASS (Caught expected -20106)');
ELSE
DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
END IF;
END;
-- G16: Enable maintenance mode, attempt DELETE enrollment, disable maintenance mode
BEGIN
trg_support_pkg.set_maintenance_mode(TRUE);
 DELETE FROM enrollments WHERE enrollment_id = 75;
trg_support_pkg.set_maintenance_mode(FALSE);
DBMS_OUTPUT.PUT_LINE('G16: FAIL (Expected error not raised)');
EXCEPTION
WHEN OTHERS THEN
trg_support_pkg.set_maintenance_mode(FALSE); -- ensure reset
IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
 DBMS_OUTPUT.PUT_LINE('G16: PASS (Caught expected -20108)');
ELSE
 DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
END IF;
    END;

-- G17: Print Audit Report
DBMS_OUTPUT.PUT_LINE(CHR(10) + '--- G17: Audit Report Summary ---');
report_pkg.audit_report(v_timestamp);

-- G18: Rollback to restore original state
ROLLBACK;
DBMS_OUTPUT.PUT_LINE(CHR(10) + '--- G18: Post-Rollback Verification ---');
 DECLARE
v_cnt NUMBER;
v_s_cnt NUMBER;
    BEGIN
SELECT COUNT(*) INTO v_cnt FROM enrollments;
SELECT COUNT(*) INTO v_s_cnt FROM students;
DBMS_OUTPUT.PUT_LINE('Enrollments count: ' || v_cnt || ' (Expected 75)');
DBMS_OUTPUT.PUT_LINE('Students count: ' || v_s_cnt || ' (Expected 50)');
SEND;
END;
/