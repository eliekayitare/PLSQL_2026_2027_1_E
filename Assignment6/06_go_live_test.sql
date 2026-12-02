-- ===========================================
-- Phase 5.1 : Go-Live test (plain SQL, one transaction, ROLLBACK at the end)
-- Run as a script (F5) in SQL Developer. NO COMMIT anywhere in this file.
-- Author  : Marwan Essameldin | ID: 28860
-- ASSUMPTION: IDs are generated with MAX()+1; if you use sequences/identity
-- columns, remove the id column from the INSERTs.
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT === BEFORE: original state ===
SELECT (SELECT COUNT(*) FROM enrollments)       AS enrollments,
       (SELECT COUNT(*) FROM students)          AS students,
       (SELECT max_students FROM courses WHERE course_id = 115) AS course115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)  AS audit_rows
FROM dual;

-- G1 -------------------------------------------------------------
DECLARE v_rows NUMBER; v_mis NUMBER;
BEGIN
  UPDATE enrollments SET score = score WHERE score IS NOT NULL;
  v_rows := SQL%ROWCOUNT;
  SELECT COUNT(*) INTO v_mis FROM enrollments
  WHERE score IS NOT NULL
  AND NVL(grade,'~') <> CASE WHEN score >= 90 THEN 'A' WHEN score >= 80 THEN 'B'
                             WHEN score >= 70 THEN 'C' WHEN score >= 60 THEN 'D' ELSE 'F' END;
  DBMS_OUTPUT.PUT_LINE('G1 ' || CASE WHEN v_mis = 0 THEN 'PASS' ELSE 'FAIL' END ||
                       ': rows updated=' || v_rows || ', mismatches=' || v_mis);
END;
/
-- G2 -------------------------------------------------------------
DECLARE v_s students%ROWTYPE;
BEGIN
  INSERT INTO students (student_id, first_name, last_name, email)
  VALUES ((SELECT MAX(student_id) + 1 FROM students), ' jane ', ' DOE', 'Jane.Doe@Email.com');
  SELECT * INTO v_s FROM students WHERE email = 'jane.doe@email.com';
  DBMS_OUTPUT.PUT_LINE('G2 ' ||
    CASE WHEN v_s.first_name = 'Jane' AND v_s.last_name = 'Doe' AND v_s.status = 'Active'
         THEN 'PASS' ELSE 'FAIL' END ||
    ': ' || v_s.first_name || ' / ' || v_s.last_name || ' / ' || v_s.email || ' / ' || v_s.status);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
END;
/
-- G3 -------------------------------------------------------------
BEGIN
  INSERT INTO students (student_id, first_name, last_name, email)
  VALUES ((SELECT MAX(student_id) + 1 FROM students), 'Bad', 'Mail', 'jane.doe-at-email');
  DBMS_OUTPUT.PUT_LINE('G3 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN DBMS_OUTPUT.PUT_LINE('G3 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM); END IF;
END;
/
-- G4 -------------------------------------------------------------
BEGIN
  UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
  DBMS_OUTPUT.PUT_LINE('G4 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN DBMS_OUTPUT.PUT_LINE('G4 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM); END IF;
END;
/
-- G5 -------------------------------------------------------------
DECLARE v_e enrollments%ROWTYPE;
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1010, 103);
  SELECT * INTO v_e FROM enrollments
  WHERE enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments WHERE student_id = 1010 AND course_id = 103);
  DBMS_OUTPUT.PUT_LINE('G5 ' ||
    CASE WHEN v_e.status = 'Active' AND TRUNC(v_e.enrollment_date) = TRUNC(SYSDATE) THEN 'PASS' ELSE 'FAIL' END ||
    ': id=' || v_e.enrollment_id || ', date=' || TO_CHAR(v_e.enrollment_date,'YYYY-MM-DD') || ', status=' || v_e.status);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
END;
/
-- G6 -------------------------------------------------------------
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1016, 110);
  DBMS_OUTPUT.PUT_LINE('G6 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN DBMS_OUTPUT.PUT_LINE('G6 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM); END IF;
END;
/
-- G7 -------------------------------------------------------------
DECLARE v_dropped NUMBER;
BEGIN
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  SELECT COUNT(*) INTO v_dropped FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
  DBMS_OUTPUT.PUT_LINE('G7 ' || CASE WHEN v_dropped >= 1 THEN 'PASS' ELSE 'FAIL' END ||
                       ': dropped enrollments of 1049 = ' || v_dropped);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
END;
/
-- G8 -------------------------------------------------------------
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1049, 105);
  DBMS_OUTPUT.PUT_LINE('G8 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN DBMS_OUTPUT.PUT_LINE('G8 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM); END IF;
END;
/
-- G9 -------------------------------------------------------------
BEGIN
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('G9 PASS: update allowed, rows=' || SQL%ROWCOUNT);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
END;
/
-- G10 ------------------------------------------------------------
DECLARE v_n NUMBER;
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1020, 115);
  DBMS_OUTPUT.PUT_LINE('G10 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  SELECT COUNT(*) INTO v_n FROM enrollments WHERE student_id = 1020 AND course_id = 115;
  IF SQLCODE = trg_support_pkg.c_err_course_full THEN
    DBMS_OUTPUT.PUT_LINE('G10 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1) || ' | rows left for 1020/115 = ' || v_n);
  ELSE DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM); END IF;
END;
/
-- G11 ------------------------------------------------------------
BEGIN
  UPDATE courses SET max_students = 2 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('G11 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN DBMS_OUTPUT.PUT_LINE('G11 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM); END IF;
END;
/
-- G12 ------------------------------------------------------------
DECLARE v_id NUMBER; v_score NUMBER; v_grade VARCHAR2(2);
BEGIN
  SELECT MAX(enrollment_id) INTO v_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;
  SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_id;
  DBMS_OUTPUT.PUT_LINE('G12 ' || CASE WHEN v_score = 87.5 AND v_grade = 'B' THEN 'PASS' ELSE 'FAIL' END ||
                       ': score=' || v_score || ', grade=' || v_grade);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
END;
/
-- G13 ------------------------------------------------------------
BEGIN
  UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G13 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN DBMS_OUTPUT.PUT_LINE('G13 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM); END IF;
END;
/
-- G14 ------------------------------------------------------------
BEGIN
  UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G14 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_grade_change THEN DBMS_OUTPUT.PUT_LINE('G14 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM); END IF;
END;
/
-- G15 ------------------------------------------------------------
BEGIN
  DELETE FROM courses WHERE course_id = 101;
  DBMS_OUTPUT.PUT_LINE('G15 FAIL: no error');
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN DBMS_OUTPUT.PUT_LINE('G15 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
  ELSE DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM); END IF;
END;
/
-- G16 ------------------------------------------------------------
BEGIN
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = 75;
    DBMS_OUTPUT.PUT_LINE('G16 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN DBMS_OUTPUT.PUT_LINE('G16 PASS: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
    ELSE DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM); END IF;
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);
END;
/
-- G17 ------------------------------------------------------------
PROMPT === G17: audit rows by action (expected I=1, U=73, D=0) ===
SELECT action, COUNT(*) AS cnt FROM enrollment_audit GROUP BY action ORDER BY action;

PROMPT === Audit report ===
BEGIN report_pkg.audit_report(TRUNC(SYSTIMESTAMP)); END;
/

-- G18 ------------------------------------------------------------
ROLLBACK;
PROMPT === G18: after ROLLBACK (expected 75 / 50 / 35 / 0) ===
SELECT (SELECT COUNT(*) FROM enrollments)       AS enrollments,
       (SELECT COUNT(*) FROM students)          AS students,
       (SELECT max_students FROM courses WHERE course_id = 115) AS course115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)  AS audit_rows
FROM dual;