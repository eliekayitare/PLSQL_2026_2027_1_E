-- ============================================================
-- SCRIPT  : 06_go_live_test.sql
-- Phase   : 5 (Go-Live test)
-- Purpose : Attack the tables with plain SQL and prove that the
--           rules R1-R11 hold. Everything runs in ONE transaction
--           and ends with ROLLBACK.
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET AUTOCOMMIT OFF
SHOW AUTOCOMMIT

-- G1: UPDATE enrollments SET score = score  (expect 71 rows, 0 mismatches)
DECLARE
  v_rows PLS_INTEGER;
  v_mis  PLS_INTEGER;
BEGIN
  UPDATE enrollments SET score = score WHERE score IS NOT NULL;
  v_rows := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_mis
  FROM   enrollments e
  WHERE  e.score IS NOT NULL
  AND    NVL(e.grade, '?') <> CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
         END;

  DBMS_OUTPUT.PUT_LINE('G1  | ' ||
    CASE WHEN v_rows = 71 AND v_mis = 0 THEN 'PASS' ELSE 'FAIL' END ||
    ' | ' || v_rows || ' rows updated; grade mismatches now: ' || v_mis);
END;
/

-- G2: INSERT a student with dirty names and e-mail, no status
DECLARE
  v_id     students.student_id%TYPE;
  v_first  students.first_name%TYPE;
  v_last   students.last_name%TYPE;
  v_email  students.email%TYPE;
  v_status students.status%TYPE;
BEGIN
  SELECT MAX(student_id) + 1 INTO v_id FROM students;
  INSERT INTO students (student_id, first_name, last_name, email)
  VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');

  SELECT first_name, last_name, email, status
  INTO   v_first, v_last, v_email, v_status
  FROM   students WHERE student_id = v_id;

  DBMS_OUTPUT.PUT_LINE('G2  | ' ||
    CASE WHEN v_first = 'Jane' AND v_last = 'Doe'
          AND v_email = 'jane.doe@email.com' AND v_status = 'Active'
         THEN 'PASS' ELSE 'FAIL' END ||
    ' | stored as ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
END;
/

-- G3: INSERT a student with an invalid e-mail (expect -20101)
DECLARE
  v_id students.student_id%TYPE;
BEGIN
  SELECT MAX(student_id) + 1 INTO v_id FROM students;
  INSERT INTO students (student_id, first_name, last_name, email)
  VALUES (v_id, 'Jane', 'Doe', 'jane.doe-at-email');
  DBMS_OUTPUT.PUT_LINE('G3  | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      DBMS_OUTPUT.PUT_LINE('G3  | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G3  | FAIL | ' || SQLERRM);
    END IF;
END;
/

-- G4: UPDATE student 1001 SET status = 'Expelled' (expect -20101)
BEGIN
  UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
  DBMS_OUTPUT.PUT_LINE('G4  | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      DBMS_OUTPUT.PUT_LINE('G4  | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G4  | FAIL | ' || SQLERRM);
    END IF;
END;
/

-- G5: INSERT enrollment (student 1010, course 103), no date, no status
DECLARE
  v_id     enrollments.enrollment_id%TYPE;
  v_date   enrollments.enrollment_date%TYPE;
  v_status enrollments.status%TYPE;
BEGIN
  SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (v_id, 1010, 103);

  SELECT enrollment_date, status INTO v_date, v_status
  FROM   enrollments WHERE enrollment_id = v_id;

  DBMS_OUTPUT.PUT_LINE('G5  | ' ||
    CASE WHEN TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active'
         THEN 'PASS' ELSE 'FAIL' END ||
    ' | enrollment ' || v_id || ' inserted with date ' ||
    TO_CHAR(v_date, 'YYYY-MM-DD') || ' and status ' || v_status);
END;
/

-- G6: INSERT enrollment (student 1016, course 110) (expect -20109)
DECLARE
  v_id enrollments.enrollment_id%TYPE;
BEGIN
  SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (v_id, 1016, 110);
  DBMS_OUTPUT.PUT_LINE('G6  | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
      DBMS_OUTPUT.PUT_LINE('G6  | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G6  | FAIL | ' || SQLERRM);
    END IF;
END;
/









-- G7: UPDATE student 1049 SET status = 'Suspended' (expect 1 enrollment Dropped)
DECLARE
  v_dropped PLS_INTEGER;
BEGIN
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

  SELECT COUNT(*) INTO v_dropped
  FROM   enrollment_audit
  WHERE  student_id = 1049 AND old_status = 'Active' AND new_status = 'Dropped';

  DBMS_OUTPUT.PUT_LINE('G7  | ' ||
    CASE WHEN v_dropped = 1 THEN 'PASS' ELSE 'FAIL' END ||
    ' | ' || v_dropped || ' enrollment(s) set to Dropped');
END;
/

-- G8: INSERT enrollment (student 1049, course 105) (expect -20102)
DECLARE
  v_id enrollments.enrollment_id%TYPE;
BEGIN
  SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (v_id, 1049, 105);
  DBMS_OUTPUT.PUT_LINE('G8  | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
      DBMS_OUTPUT.PUT_LINE('G8  | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G8  | FAIL | ' || SQLERRM);
    END IF;
END;
/

-- G9: UPDATE course 115 SET max_students = 3 (allowed, 3 Active enrollments)
DECLARE
  v_rows PLS_INTEGER;
BEGIN
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  v_rows := SQL%ROWCOUNT;
  DBMS_OUTPUT.PUT_LINE('G9  | ' ||
    CASE WHEN v_rows = 1 THEN 'PASS' ELSE 'FAIL' END ||
    ' | allowed, ' || v_rows || ' row updated');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G9  | FAIL | ' || SQLERRM);
END;
/

-- G10: INSERT enrollment (student 1020, course 115) (expect -20103, insert undone)
DECLARE
  v_id   enrollments.enrollment_id%TYPE;
  v_code PLS_INTEGER;
  v_msg  VARCHAR2(500);
  v_cnt  PLS_INTEGER;
BEGIN
  SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (v_id, 1020, 115);
  DBMS_OUTPUT.PUT_LINE('G10 | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    v_code := SQLCODE;
    v_msg  := SQLERRM;
    SELECT COUNT(*) INTO v_cnt
    FROM   enrollments WHERE course_id = 115 AND status = 'Active';
    IF v_code = trg_support_pkg.c_err_course_full AND v_cnt = 3 THEN
      DBMS_OUTPUT.PUT_LINE('G10 | PASS | ' || v_msg ||
        ' | Active in course 115 after the error: ' || v_cnt);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G10 | FAIL | ' || v_msg ||
        ' | Active in course 115: ' || v_cnt);
    END IF;
END;
/

-- G11: UPDATE course 115 SET max_students = 2 (expect -20107)
BEGIN
  UPDATE courses SET max_students = 2 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('G11 | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
      DBMS_OUTPUT.PUT_LINE('G11 | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G11 | FAIL | ' || SQLERRM);
    END IF;
END;
/

-- G12: UPDATE the G5 enrollment SET score = 87.3 (expect 87.5 and B)
DECLARE
  v_id    enrollments.enrollment_id%TYPE;
  v_score enrollments.score%TYPE;
  v_grade enrollments.grade%TYPE;
BEGIN
  SELECT enrollment_id INTO v_id
  FROM   enrollments WHERE student_id = 1010 AND course_id = 103;

  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;

  SELECT score, grade INTO v_score, v_grade
  FROM   enrollments WHERE enrollment_id = v_id;

  DBMS_OUTPUT.PUT_LINE('G12 | ' ||
    CASE WHEN v_score = 87.5 AND v_grade = 'B' THEN 'PASS' ELSE 'FAIL' END ||
    ' | enrollment ' || v_id || ' stored as ' || v_score || ' / ' || v_grade);
END;
/












-- G13: UPDATE enrollment 5 SET score = 105 (expect -20104)
BEGIN
  UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G13 | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
      DBMS_OUTPUT.PUT_LINE('G13 | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G13 | FAIL | ' || SQLERRM);
    END IF;
END;
/

-- G14: UPDATE enrollment 5 SET grade = 'A' (expect -20105)
BEGIN
  UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G14 | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
      DBMS_OUTPUT.PUT_LINE('G14 | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G14 | FAIL | ' || SQLERRM);
    END IF;
END;
/

-- G15: DELETE course 101 (expect -20106)
BEGIN
  DELETE FROM courses WHERE course_id = 101;
  DBMS_OUTPUT.PUT_LINE('G15 | FAIL | no error was raised');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
      DBMS_OUTPUT.PUT_LINE('G15 | PASS | ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G15 | FAIL | ' || SQLERRM);
    END IF;
END;
/

-- G16: maintenance mode on, DELETE enrollment 75, maintenance mode off (expect -20108)
BEGIN
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = 75;
    DBMS_OUTPUT.PUT_LINE('G16 | FAIL | no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('G16 | PASS | ' || SQLERRM);
      ELSE
        DBMS_OUTPUT.PUT_LINE('G16 | FAIL | ' || SQLERRM);
      END IF;
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);
END;
/

-- G17: count ENROLLMENT_AUDIT rows by action (expect I=1, U=73, D=0)
DECLARE
  v_i PLS_INTEGER;
  v_u PLS_INTEGER;
  v_d PLS_INTEGER;
BEGIN
  SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
         COUNT(CASE WHEN action = 'U' THEN 1 END),
         COUNT(CASE WHEN action = 'D' THEN 1 END)
  INTO   v_i, v_u, v_d
  FROM   enrollment_audit;

  DBMS_OUTPUT.PUT_LINE('G17 | ' ||
    CASE WHEN v_i = 1 AND v_u = 73 AND v_d = 0 THEN 'PASS' ELSE 'FAIL' END ||
    ' | I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d);
END;
/

SELECT action, COUNT(*) AS audit_rows
FROM   enrollment_audit
GROUP BY action
ORDER BY action;

-- Audit report before the end
BEGIN
  report_pkg.audit_report;
END;
/

-- Undo everything
ROLLBACK;

-- G18: the data is back to its original state
DECLARE
  v_enr   PLS_INTEGER;
  v_stu   PLS_INTEGER;
  v_seats courses.max_students%TYPE;
  v_aud   PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_enr FROM enrollments;
  SELECT COUNT(*) INTO v_stu FROM students;
  SELECT max_students INTO v_seats FROM courses WHERE course_id = 115;
  SELECT COUNT(*) INTO v_aud FROM enrollment_audit;

  DBMS_OUTPUT.PUT_LINE('G18 | ' ||
    CASE WHEN v_enr = 75 AND v_stu = 50 AND v_seats = 35 AND v_aud = 0
         THEN 'PASS' ELSE 'FAIL' END ||
    ' | enrollments = ' || v_enr || ', students = ' || v_stu ||
    ', course 115 seats = ' || v_seats || ', audit rows = ' || v_aud);
END;
/

SELECT (SELECT COUNT(*) FROM enrollments)       AS enrollments,
       (SELECT COUNT(*) FROM students)          AS students,
       (SELECT max_students FROM courses
        WHERE course_id = 115)                  AS seats_course_115,
       (SELECT COUNT(*) FROM enrollment_audit)  AS audit_rows
FROM dual;


