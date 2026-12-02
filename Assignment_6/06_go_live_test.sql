-- =====================================================================
-- INSY 8311 - Assignment 6 - Phase 5.1
-- Script  : 06_go_live_test.sql
-- Purpose : "Go-Live" test: attacks the tables with PLAIN SQL statements
--           (not with registrar_pkg) to prove that the rules R1-R11 hold
--           whatever way the data is changed.
-- Rules   : - one transaction: no COMMIT, no DDL; it ends with ROLLBACK
--           - each test G1 - G18 is in its own inner block
--           - a test that expects an error compares SQLCODE with the
--             constant of trg_support_pkg and prints PASS or FAIL
--           - IDs that are created during the test are found with SQL
-- Note    : G2 inserts into STUDENTS with the columns student_id,
--           first_name, last_name, email. If your STUDENTS table has
--           another NOT NULL column without default, add it to the two
--           INSERT statements of G2 and G3.
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK ON

ROLLBACK;
SET TRANSACTION NAME 'go_live_test';

DECLARE
  -- state at the start (G18 compares with it)
  v_start        TIMESTAMP := SYSTIMESTAMP;
  v_enr_start    PLS_INTEGER;
  v_stu_start    PLS_INTEGER;
  v_audit_start  PLS_INTEGER;
  v_mis_start    PLS_INTEGER;
  v_max115_start courses.max_students%TYPE;

  -- results
  v_pass PLS_INTEGER := 0;
  v_fail PLS_INTEGER := 0;

  -- values passed from one test to the next
  v_graded    PLS_INTEGER;
  v_g5_id     enrollments.enrollment_id%TYPE;
  v_g7_active PLS_INTEGER;

  -- work variables
  v_id     NUMBER;
  v_n      PLS_INTEGER;
  v_n2     PLS_INTEGER;
  v_first  students.first_name%TYPE;
  v_last   students.last_name%TYPE;
  v_mail   students.email%TYPE;
  v_status students.status%TYPE;
  v_date   enrollments.enrollment_date%TYPE;
  v_estat  enrollments.status%TYPE;
  v_score  enrollments.score%TYPE;
  v_grade  enrollments.grade%TYPE;
  v_max_now courses.max_students%TYPE;
  v_i      PLS_INTEGER;
  v_u      PLS_INTEGER;
  v_d      PLS_INTEGER;

  -- prints one result line and counts it
  PROCEDURE result (p_test IN VARCHAR2, p_ok IN BOOLEAN, p_msg IN VARCHAR2) IS
  BEGIN
    IF p_ok THEN
      v_pass := v_pass + 1;
    ELSE
      v_fail := v_fail + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5) || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END
                         || ' - ' || p_msg);
  END result;

  -- number of graded enrollments whose grade is not the one R5 gives
  FUNCTION mismatches RETURN PLS_INTEGER IS
    v PLS_INTEGER;
  BEGIN
    SELECT COUNT(*)
    INTO   v
    FROM   enrollments e
    WHERE  e.score IS NOT NULL
    AND    NVL(e.grade, '#') <> CASE
                                  WHEN e.score >= 90 THEN 'A'
                                  WHEN e.score >= 80 THEN 'B'
                                  WHEN e.score >= 70 THEN 'C'
                                  WHEN e.score >= 60 THEN 'D'
                                  ELSE 'F'
                                END;
    RETURN v;
  END mismatches;
BEGIN
  SELECT COUNT(*) INTO v_enr_start   FROM enrollments;
  SELECT COUNT(*) INTO v_stu_start   FROM students;
  SELECT COUNT(*) INTO v_audit_start FROM enrollment_audit;
  SELECT max_students INTO v_max115_start FROM courses WHERE course_id = 115;
  v_mis_start := mismatches;
  DBMS_OUTPUT.PUT_LINE('Start: ' || v_enr_start || ' enrollments, ' || v_stu_start
                       || ' students, course 115 has ' || v_max115_start || ' seats, '
                       || v_audit_start || ' audit rows, ' || v_mis_start
                       || ' grade mismatches');
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));

  -- -------------------------------------------------------------------
  -- G1  R5, R6, R7: UPDATE score = score repairs every wrong grade
  -- -------------------------------------------------------------------
  BEGIN
    SELECT COUNT(*) INTO v_graded FROM enrollments WHERE score IS NOT NULL;
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_n := SQL%ROWCOUNT;
    v_n2 := mismatches;
    result('G1', v_n = v_graded AND v_n2 = 0,
           v_n || ' rows updated (graded rows: ' || v_graded || ', brief: 71); grade mismatches '
           || v_mis_start || ' -> ' || v_n2);
  EXCEPTION
    WHEN OTHERS THEN result('G1', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  -- -------------------------------------------------------------------
  -- G2  R1: messy student is cleaned, status defaults to Active
  -- -------------------------------------------------------------------
  BEGIN
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');

    SELECT first_name, last_name, email, status
    INTO   v_first, v_last, v_mail, v_status
    FROM   students
    WHERE  student_id = v_id;

    result('G2', v_first = 'Jane' AND v_last = 'Doe'
                 AND v_mail = 'jane.doe@email.com' AND v_status = 'Active',
           'stored as ' || v_first || ' / ' || v_last || ' / ' || v_mail || ' / ' || v_status);
  EXCEPTION
    WHEN OTHERS THEN result('G2', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  -- -------------------------------------------------------------------
  -- G3  R1: e-mail without '@' is refused (-20101)
  -- -------------------------------------------------------------------
  BEGIN
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id, 'Jane', 'Doe', 'jane.doe-at-email');
    result('G3', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
        result('G3', TRUE, SQLERRM);
      ELSE
        result('G3', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G4  R1: status 'Expelled' is refused (-20101)
  -- -------------------------------------------------------------------
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    result('G4', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
        result('G4', TRUE, SQLERRM);
      ELSE
        result('G4', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G5  R2: date and status are filled in
  -- -------------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103);

    -- the new enrollment is found with SQL (the highest ID of this pair)
    SELECT MAX(enrollment_id) INTO v_g5_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    SELECT enrollment_date, status INTO v_date, v_estat
    FROM   enrollments
    WHERE  enrollment_id = v_g5_id;

    result('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_estat = 'Active',
           'enrollment ' || v_g5_id || ' inserted with date ' || TO_CHAR(v_date, 'YYYY-MM-DD')
           || ' and status ' || v_estat);
  EXCEPTION
    WHEN OTHERS THEN result('G5', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  -- -------------------------------------------------------------------
  -- G6  R11: GPA too low for the 500-level course (-20109)
  -- -------------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    result('G6', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
        result('G6', TRUE, SQLERRM);
      ELSE
        result('G6', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G7  R8: suspending student 1049 drops the Active enrollment
  -- -------------------------------------------------------------------
  BEGIN
    SELECT COUNT(*) INTO v_g7_active
    FROM   enrollments
    WHERE  student_id = 1049 AND status = 'Active';

    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

    SELECT COUNT(*) INTO v_n
    FROM   enrollments
    WHERE  student_id = 1049 AND status = 'Active';

    result('G7', v_g7_active = 1 AND v_n = 0,
           v_g7_active || ' Active enrollment(s) before, ' || v_n
           || ' after: ' || v_g7_active || ' set to Dropped (brief: 1)');
  EXCEPTION
    WHEN OTHERS THEN result('G7', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  -- -------------------------------------------------------------------
  -- G8  R3: the suspended student cannot be enrolled (-20102)
  -- -------------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1049, 105);
    result('G8', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
        result('G8', TRUE, SQLERRM);
      ELSE
        result('G8', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G9  R9: max_students = 3 is allowed (3 Active enrollments)
  -- -------------------------------------------------------------------
  BEGIN
    SELECT COUNT(*) INTO v_n
    FROM   enrollments
    WHERE  course_id = 115 AND status = 'Active';

    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    result('G9', SQL%ROWCOUNT = 1,
           'max_students = 3 allowed, course 115 has ' || v_n || ' Active enrollments');
  EXCEPTION
    WHEN OTHERS THEN result('G9', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  -- -------------------------------------------------------------------
  -- G10 R4: the course is full, the insert is undone (-20103)
  -- -------------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    result('G10', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      SELECT COUNT(*) INTO v_n
      FROM   enrollments
      WHERE  student_id = 1020 AND course_id = 115;

      IF SQLCODE = trg_support_pkg.c_err_course_full AND v_n = 0 THEN
        result('G10', TRUE, SQLERRM || ' (insert undone)');
      ELSE
        result('G10', FALSE, SQLCODE || ' ' || SQLERRM || ' (rows left: ' || v_n || ')');
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G11 R9: max_students = 2 is below the 3 Active enrollments (-20107)
  -- -------------------------------------------------------------------
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    result('G11', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
        result('G11', TRUE, SQLERRM);
      ELSE
        result('G11', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G12 R5, R6: 87.3 is stored as 87.5, grade B (enrollment of G5)
  -- -------------------------------------------------------------------
  BEGIN
    -- the G5 enrollment is found again with SQL
    SELECT MAX(enrollment_id) INTO v_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;

    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments
    WHERE  enrollment_id = v_id;

    result('G12', v_score = 87.5 AND v_grade = 'B',
           'enrollment ' || v_id || ' stored as ' || v_score || ', grade ' || v_grade);
  EXCEPTION
    WHEN OTHERS THEN result('G12', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  -- -------------------------------------------------------------------
  -- G13 R5: score 105 is refused (-20104)
  -- -------------------------------------------------------------------
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    result('G13', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
        result('G13', TRUE, SQLERRM);
      ELSE
        result('G13', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G14 R6: the grade cannot be changed on its own (-20105)
  -- -------------------------------------------------------------------
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    result('G14', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
        result('G14', TRUE, SQLERRM);
      ELSE
        result('G14', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G15 R9: a course with enrollments cannot be deleted (-20106)
  -- -------------------------------------------------------------------
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    result('G15', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
        result('G15', TRUE, SQLERRM);
      ELSE
        result('G15', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G16 R10: maintenance mode on, DELETE refused (-20108), mode off again
  -- -------------------------------------------------------------------
  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments WHERE enrollment_id = 75;
    trg_support_pkg.set_maintenance_mode(FALSE);
    result('G16', FALSE, 'no error was raised');
  EXCEPTION
    WHEN OTHERS THEN
      trg_support_pkg.set_maintenance_mode(FALSE);      -- always switch it off again
      IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
        result('G16', TRUE, SQLERRM);
      ELSE
        result('G16', FALSE, SQLCODE || ' ' || SQLERRM);
      END IF;
  END;

  -- -------------------------------------------------------------------
  -- G17 R7: audit rows of this run, by action
  -- -------------------------------------------------------------------
  BEGIN
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO   v_i, v_u, v_d
    FROM   enrollment_audit
    WHERE  changed_at >= v_start;


    result('G17', v_i = 1 AND v_u = v_graded + v_g7_active + 1 AND v_d = 0,
           'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d
           || ' (expected I = 1, U = ' || (v_graded + v_g7_active + 1) || ', D = 0; brief: 1 / 73 / 0)');
  EXCEPTION
    WHEN OTHERS THEN result('G17', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  -- the audit report of this run (before the end of the test)
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
  report_pkg.audit_report(v_start);
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));

  -- -------------------------------------------------------------------
  -- G18 after ROLLBACK 
  -- -------------------------------------------------------------------
  ROLLBACK;

  BEGIN
    SELECT COUNT(*) INTO v_n FROM enrollments;
    SELECT COUNT(*) INTO v_n2 FROM students;
    SELECT max_students INTO v_max_now FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_i FROM enrollment_audit;

    result('G18', v_n = v_enr_start AND v_n2 = v_stu_start AND v_max_now = v_max115_start
                  AND v_i = v_audit_start AND mismatches = v_mis_start,
           v_n || ' enrollments, ' || v_n2 || ' students, course 115 back to ' || v_max_now
           || ' seats, ' || v_i || ' audit rows, ' || mismatches || ' grade mismatches');
  EXCEPTION
    WHEN OTHERS THEN result('G18', FALSE, SQLCODE || ' ' || SQLERRM);
  END;

  DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
  DBMS_OUTPUT.PUT_LINE('Go-Live summary: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

-- ---------------------------------------------------------------------
-- G18 proof 
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments,
       (SELECT COUNT(*) FROM students)                             AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows
FROM   dual;

-- the maintenance mode is off
DECLARE
  v_off VARCHAR2(3) := CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'NO' ELSE 'YES' END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Maintenance mode switched off: ' || v_off);
END;
/
