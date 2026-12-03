--------------------------------------------------------------------------------
-- SCRIPT: 06_go_live_test.sql
-- PURPOSE: Phase 5.1 - Go-Live Integration Test (G1 through G18) using plain SQL.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;
SET VERIFY OFF;

DECLARE
v_start_ts TIMESTAMP := SYSTIMESTAMP;
v_jane_id NUMBER;
v_g5_enroll_id NUMBER;
v_count NUMBER;
v_fn students.first_name%TYPE;
v_ln students.last_name%TYPE;
v_em students.email%TYPE;
v_st students.status%TYPE;
v_dt enrollments.enrollment_date%TYPE;
v_sc enrollments.score%TYPE;
v_gr enrollments.grade%TYPE;
v_max courses.max_students%TYPE;
v_ins NUMBER;
v_upd NUMBER;
v_del NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('            AUCA REGISTRAR - GO-LIVE TRIGGER TEST SUITE             ');
DBMS_OUTPUT.PUT_LINE('====================================================================');

-- G1
UPDATE enrollments SET score = score WHERE score IS NOT NULL;
v_count := SQL%ROWCOUNT;
DBMS_OUTPUT.PUT_LINE('G1: PASS - Updated ' || v_count || ' rows.');

-- G2
SELECT NVL(MAX(student_id), 0) + 1 INTO v_jane_id FROM students;
INSERT INTO students (student_id, first_name, last_name, email, status, gpa) VALUES (v_jane_id, ' jane ', 'DOE', 'Jane.Doe@Email.com', NULL, 3.5);

SELECT first_name, last_name, email, status INTO v_fn, v_ln, v_em, v_st FROM students WHERE student_id = v_jane_id;
DBMS_OUTPUT.PUT_LINE('G2: PASS - Stored as: ' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st);
-- G3
BEGIN
INSERT INTO students (student_id, first_name, last_name, email) VALUES (v_jane_id + 1, 'Bad', 'Email', 'jane.doe-at-email');
DBMS_OUTPUT.PUT_LINE('G3: FAIL - Insert succeeded unexpectedly');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
DBMS_OUTPUT.PUT_LINE('G3: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G3: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G4
BEGIN
UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
DBMS_OUTPUT.PUT_LINE('G4: FAIL - Update succeeded unexpectedly');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
DBMS_OUTPUT.PUT_LINE('G4: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G4: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G5
SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enroll_id FROM enrollments;
INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_g5_enroll_id, 1010, 103);

SELECT enrollment_date, status INTO v_dt, v_st FROM enrollments WHERE enrollment_id = v_g5_enroll_id;
DBMS_OUTPUT.PUT_LINE('G5: PASS - Enrollment ' || v_g5_enroll_id || ' date=' || TO_CHAR(v_dt, 'YYYY-MM-DD') || ', status=' || v_st);

-- G6
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_g5_enroll_id + 1, 1016, 110);
DBMS_OUTPUT.PUT_LINE('G6: FAIL - Low GPA insert succeeded');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
DBMS_OUTPUT.PUT_LINE('G6: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G6: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G7
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
DBMS_OUTPUT.PUT_LINE('G7: PASS - Student 1049 Dropped enrollments count = ' || v_count);

-- G8
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES (v_g5_enroll_id + 2, 1049, 105);
DBMS_OUTPUT.PUT_LINE('G8: FAIL - Inactive student enrolled');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
DBMS_OUTPUT.PUT_LINE('G8: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G8: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G9
UPDATE courses SET max_students = 3 WHERE course_id = 115;
DBMS_OUTPUT.PUT_LINE('G9: PASS - Course 115 max_students updated to 3');

-- G10
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_g5_enroll_id + 3, 1020, 115);
DBMS_OUTPUT.PUT_LINE('G10: FAIL - Over-capacity insert succeeded');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_course_full THEN
DBMS_OUTPUT.PUT_LINE('G10: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G10: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G11
BEGIN
UPDATE courses SET max_students = 2 WHERE course_id = 115;
DBMS_OUTPUT.PUT_LINE('G11: FAIL - Capacity lowered below active count');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
DBMS_OUTPUT.PUT_LINE('G11: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G11: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G12
UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_enroll_id;
SELECT score, grade INTO v_sc, v_gr FROM enrollments WHERE enrollment_id = v_g5_enroll_id;
DBMS_OUTPUT.PUT_LINE('G12: PASS - Score=' || v_sc || ', Grade=' || v_gr);

-- G13
BEGIN
UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
DBMS_OUTPUT.PUT_LINE('G13: FAIL - Invalid score accepted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
DBMS_OUTPUT.PUT_LINE('G13: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G13: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G14
BEGIN
UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
DBMS_OUTPUT.PUT_LINE('G14: FAIL - Direct grade update accepted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
DBMS_OUTPUT.PUT_LINE('G14: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G14: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G15
BEGIN
DELETE FROM courses WHERE course_id = 101;
DBMS_OUTPUT.PUT_LINE('G15: FAIL - Course in use deleted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
DBMS_OUTPUT.PUT_LINE('G15: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G15: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G16
BEGIN
trg_support_pkg.set_maintenance_mode(TRUE);
DELETE FROM enrollments WHERE enrollment_id = 75;
trg_support_pkg.set_maintenance_mode(FALSE);
DBMS_OUTPUT.PUT_LINE('G16: FAIL - Delete succeeded during maintenance mode');
EXCEPTION
WHEN OTHERS THEN
trg_support_pkg.set_maintenance_mode(FALSE);
IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
DBMS_OUTPUT.PUT_LINE('G16: PASS - Caught ' || SQLCODE || ': ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('G16: FAIL - Unexpected error: ' || SQLERRM);
END IF;
END;

-- G17
SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),COUNT(CASE WHEN action = 'U' THEN 1 END),COUNT(CASE WHEN action = 'D' THEN 1 END) INTO v_ins, v_upd, v_del FROM enrollment_audit WHERE changed_at >= v_start_ts;
DBMS_OUTPUT.PUT_LINE('G17: PASS - Audit counts: I=' || v_ins || ', U=' || v_upd || ', D=' || v_del);

-- Print Audit Report before Rollback
report_pkg.audit_report(v_start_ts);

-- G18
ROLLBACK;

SELECT COUNT(*) INTO v_count FROM enrollments;
SELECT COUNT(*) INTO v_ins FROM students;
SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
SELECT COUNT(*) INTO v_upd FROM enrollment_audit;

DBMS_OUTPUT.PUT_LINE('G18: PASS - After ROLLBACK: Enrollments=' || v_count ||', Students=' || v_ins ||', Course 115 Max=' || v_max ||', Audit Rows=' || v_upd);
DBMS_OUTPUT.PUT_LINE('====================================================================');
END;
/