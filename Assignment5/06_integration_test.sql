-- Phase 5: P1-P15, one transaction, rolled back by the caller.
-- Author: Ngarambe Owen Bruno | ID: 28038
-- Run as a script (F5). Actual results are printed, not assumed.
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 220;
SET PAGESIZE 100;
VARIABLE before_enrollments NUMBER
VARIABLE before_logs NUMBER
VARIABLE last_log_id NUMBER

BEGIN
  SELECT COUNT(*) INTO :before_enrollments FROM enrollments;
  SELECT COUNT(*), NVL(MAX(log_id), 0) INTO :before_logs, :last_log_id
  FROM registrar_log;
END;
/

-- Check the test fixture first. Keep the prescribed calls even if local data differs.
SELECT course_id, course_code, max_students, semester
FROM courses WHERE course_id IN (103, 104, 115)
   OR course_code IN ('CS101', 'CS202', 'CS501', 'ENG101') ORDER BY course_id;
SELECT student_id, status, gpa FROM students
WHERE student_id IN (1001, 1010, 1016, 1020, 1030, 1049) ORDER BY student_id;

DECLARE
  l_message VARCHAR2(400);
  l_enrollment_id NUMBER;
  l_before_score NUMBER;
  l_after_score NUMBER;
  l_old_gpa NUMBER;
  l_new_gpa NUMBER;
  l_seats_id NUMBER;
  l_seats_code NUMBER;
  l_tuition1 NUMBER;
  l_tuition2 NUMBER;
  l_score NUMBER;
  l_grade VARCHAR2(2);
  l_p1_succeeded BOOLEAN := FALSE;

  -- Print both the lecturer's expectation and the observed result.
  PROCEDURE result(p_test IN VARCHAR2, p_expected IN VARCHAR2,
                   p_actual IN VARCHAR2, p_pass IN BOOLEAN) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_test || ' | Expected: ' || p_expected);
    DBMS_OUTPUT.PUT_LINE('Actual: ' || p_actual || ' | ' ||
      CASE WHEN p_pass THEN 'PASS' ELSE 'DIFFERS - check baseline data' END);
  END;
BEGIN
  registrar_pkg.reset_session;
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses SET max_students = 3 WHERE course_id = 115;

  registrar_pkg.enroll_student(1010, 103, l_message);
  result('P1', 'Enrolled', l_message, l_message LIKE 'Enrolled:%');
  l_p1_succeeded := l_message LIKE 'Enrolled:%';
  -- Find the enrollment from its keys; do not assume a sequence value.
  SELECT MAX(enrollment_id) INTO l_enrollment_id FROM enrollments
  WHERE student_id = 1010 AND course_id = 103 AND status = 'Active';

  registrar_pkg.enroll_student(1001, 'CS101', l_message);
  result('P2', 'Rejected: ALREADY ENROLLED', l_message,
         l_message = 'Rejected: ALREADY ENROLLED');
  registrar_pkg.enroll_student(1016, 'CS501', l_message);
  result('P3', 'Rejected: GPA TOO LOW', l_message,
         l_message = 'Rejected: GPA TOO LOW');
  registrar_pkg.enroll_student(1049, 104, l_message);
  result('P4', 'Rejected: STUDENT NOT ACTIVE', l_message,
         l_message = 'Rejected: STUDENT NOT ACTIVE');
  registrar_pkg.enroll_student(1020, 'ENG101', l_message);
  result('P5', 'Rejected: COURSE FULL', l_message,
         l_message = 'Rejected: COURSE FULL');
  registrar_pkg.enroll_student(1030, 'XX999', l_message);
  result('P6', 'Rejected: COURSE NOT FOUND', l_message,
         l_message = 'Rejected: COURSE NOT FOUND');

  l_seats_id := reg_util_pkg.seats_left(103);
  l_seats_code := reg_util_pkg.seats_left('CS202');
  result('P7', '14 and 14', NVL(TO_CHAR(l_seats_id), 'NULL') || ' and ' ||
         NVL(TO_CHAR(l_seats_code), 'NULL'), l_seats_id = 14 AND l_seats_code = 14);

  IF l_p1_succeeded THEN
    registrar_pkg.record_score(l_enrollment_id, 87.3, l_message);
    SELECT MAX(score), MAX(grade) INTO l_score, l_grade FROM enrollments
    WHERE enrollment_id = l_enrollment_id;
    result('P8', 'Score saved: 87.5 (B)', l_message,
           l_score = 87.5 AND l_grade = 'B');
  ELSE
    DBMS_OUTPUT.PUT_LINE('P8 | NOT RUN: P1 did not create an enrollment');
  END IF;

  SELECT MAX(score) INTO l_before_score FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, l_message);
  SELECT MAX(score) INTO l_after_score FROM enrollments WHERE enrollment_id = 5;
  result('P9', 'Rejected, score unchanged', l_message || '; before=' ||
         NVL(TO_CHAR(l_before_score), 'NULL') || '; after=' ||
         NVL(TO_CHAR(l_after_score), 'NULL'), l_message LIKE 'Rejected:%' AND
         (l_before_score = l_after_score OR
          (l_before_score IS NULL AND l_after_score IS NULL)));

  registrar_pkg.recalculate_gpa(1010, l_old_gpa, l_new_gpa);
  result('P10', '2.80 -> 3.05', l_old_gpa || ' -> ' || l_new_gpa,
         l_old_gpa = 2.8 AND l_new_gpa = 3.05);
  l_tuition1 := report_pkg.tuition_for_student(1001);
  l_tuition2 := report_pkg.tuition_for_student(1010);
  result('P11', 'RWF 2,100,000 and RWF 1,500,000',
         reg_util_pkg.format_rwf(l_tuition1) || ' and ' ||
         reg_util_pkg.format_rwf(l_tuition2), l_tuition1 = 2100000 AND l_tuition2 = 1500000);

  DBMS_OUTPUT.PUT_LINE('P12 | Expected counters: 1, 5, 1, 1, 1');
  registrar_pkg.print_session_summary;
  DBMS_OUTPUT.PUT_LINE('Log rows created during this test:');
  FOR r IN (SELECT action, COUNT(*) AS total FROM registrar_log
            WHERE log_id > :last_log_id GROUP BY action ORDER BY action) LOOP
    DBMS_OUTPUT.PUT_LINE(r.action || ': ' || r.total);
  END LOOP;
EXCEPTION WHEN OTHERS THEN
  ROLLBACK;
  RAISE;
END;
/

-- Roll back before P13 so the unchanged counters can answer README question 3.
ROLLBACK;
PROMPT After ROLLBACK, before reset: counters still describe attempted session work.
BEGIN
  registrar_pkg.print_session_summary;
  DBMS_OUTPUT.PUT_LINE('P13 | reset_session: all counters should be zero');
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;
END;
/

-- P14: dynamic compilation lets us capture the expected error without failing the script.
-- The direct call stays commented out for a clean full run:
-- BEGIN DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103)); END;
-- /
BEGIN
  BEGIN
    EXECUTE IMMEDIATE
      'BEGIN DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103)); END;';
    RAISE_APPLICATION_ERROR(-20014, 'P14 failed: private routine was callable');
  EXCEPTION WHEN OTHERS THEN
    IF INSTR(SQLERRM, 'PLS-00302') > 0 THEN
      DBMS_OUTPUT.PUT_LINE('P14 PASS: private routine is hidden');
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
    ELSE RAISE;
    END IF;
  END;
END;
/

PROMPT P15: compare original counts and the expected 75 enrollments.
SELECT COUNT(*) AS enrollments_after_rollback, :before_enrollments AS original_count,
       CASE WHEN COUNT(*) = :before_enrollments THEN 'PASS' ELSE 'FAIL' END AS restored,
       CASE WHEN COUNT(*) = 75 THEN 'PASS' ELSE 'DIFFERS FROM LAB BASELINE' END AS expected_75
FROM enrollments;
SELECT COUNT(*) AS logs_after_rollback, :before_logs AS original_count,
       CASE WHEN COUNT(*) = :before_logs THEN 'PASS' ELSE 'FAIL' END AS restored
FROM registrar_log;
SELECT COUNT(*) AS test_logs_remaining FROM registrar_log WHERE log_id > :last_log_id;

SELECT object_name, object_type, status FROM user_objects
WHERE object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER BY object_name, object_type;

-- Additional lab-data check: resolve course IDs by code. This does not change
-- the prescribed P1-P15 calls or conceal any differences in their results.
DECLARE
  l_cs_id courses.course_id%TYPE;
  l_eng_id courses.course_id%TYPE;
  l_new_id enrollments.enrollment_id%TYPE;
  l_message VARCHAR2(400);
  l_score NUMBER;
  l_grade enrollments.grade%TYPE;
  l_active NUMBER;
BEGIN
  SELECT course_id INTO l_cs_id FROM courses WHERE course_code = 'CS202';
  SELECT course_id INTO l_eng_id FROM courses WHERE course_code = 'ENG101';
  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('LAB CHECK: CS202 ID=' || l_cs_id || ', ENG101 ID=' || l_eng_id);
  registrar_pkg.enroll_student(1010, l_cs_id, l_message);
  DBMS_OUTPUT.PUT_LINE('Lab enrollment: ' || l_message);
  IF l_message LIKE 'Enrolled:%' THEN
    SELECT MAX(enrollment_id) INTO l_new_id FROM enrollments
    WHERE student_id = 1010 AND course_id = l_cs_id AND status = 'Active';
    registrar_pkg.record_score(l_new_id, 87.3, l_message);
    SELECT score, grade INTO l_score, l_grade FROM enrollments
    WHERE enrollment_id = l_new_id;
    DBMS_OUTPUT.PUT_LINE('Lab score: ' || l_message || ' | stored: ' ||
                         l_score || ' (' || l_grade || ')');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Lab score skipped: no new enrollment was created');
  END IF;
  SELECT COUNT(*) INTO l_active FROM enrollments
  WHERE course_id = l_eng_id AND status = 'Active';
  UPDATE courses SET max_students = l_active WHERE course_id = l_eng_id;
  registrar_pkg.enroll_student(1020, 'ENG101', l_message);
  DBMS_OUTPUT.PUT_LINE('Lab full-course check: ' || l_message);
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Lab check changes rolled back');
EXCEPTION WHEN OTHERS THEN
  ROLLBACK;
  RAISE;
END;
/
