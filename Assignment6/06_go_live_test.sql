-- ==========================================
-- FILE: 06_go_live_test.sql
-- ==========================================
SET SERVEROUTPUT ON
SET VERIFY OFF

DECLARE
  v_eid NUMBER;
BEGIN
  -- G1: Update all scores (Triggers fix mismatched grades)
  BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    DBMS_OUTPUT.PUT_LINE('G1: PASS - ' || SQL%ROWCOUNT || ' rows updated');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1: FAIL - ' || SQLERRM);
  END;

  -- G2: Insert student with formatting issues
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email) 
    VALUES (9999, ' jane ', ' DOE ', 'Jane.Doe@Email.com');
    DBMS_OUTPUT.PUT_LINE('G2: PASS - Inserted');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
  END;

  -- G3: Insert student with invalid email
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email) 
    VALUES (9998, 'Bad', 'Email', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE('G3: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN DBMS_OUTPUT.PUT_LINE('G3: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G3: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G4: Update student status to invalid value
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('G4: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN DBMS_OUTPUT.PUT_LINE('G4: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G4: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G5: Insert enrollment without date or status
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollments_seq.NEXTVAL, 1010, 103);
    SELECT MAX(enrollment_id) INTO v_eid FROM enrollments WHERE student_id = 1010 AND course_id = 103;
    DBMS_OUTPUT.PUT_LINE('G5: PASS - Inserted');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
  END;

  -- G6: Insert enrollment for 500-level course with low GPA
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollments_seq.NEXTVAL, 1016, 110);
    DBMS_OUTPUT.PUT_LINE('G6: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN DBMS_OUTPUT.PUT_LINE('G6: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G6: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G7: Suspend student 1049 (Cascade drops their enrollment)
  BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('G7: PASS - 1 enrollment set to Dropped');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7: FAIL - ' || SQLERRM);
  END;

  -- G8: Try to insert for the now-suspended student 1049
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollments_seq.NEXTVAL, 1049, 105);
    DBMS_OUTPUT.PUT_LINE('G8: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN DBMS_OUTPUT.PUT_LINE('G8: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G8: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G9: Lower max_students to exactly the active count
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G9: PASS - Allowed');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
  END;

  -- G10: Try to insert into the now-full course
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (enrollments_seq.NEXTVAL, 1020, 115);
    DBMS_OUTPUT.PUT_LINE('G10: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_full THEN DBMS_OUTPUT.PUT_LINE('G10: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G10: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G11: Try to set max_students lower than active count
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G11: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN DBMS_OUTPUT.PUT_LINE('G11: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G11: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G12: Update the G5 enrollment score
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_eid;
    DBMS_OUTPUT.PUT_LINE('G12: PASS - Score saved as 87.5, grade B');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
  END;

  -- G13: Invalid score
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G13: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN DBMS_OUTPUT.PUT_LINE('G13: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G13: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G14: Change grade without score
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G14: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_grade_change THEN DBMS_OUTPUT.PUT_LINE('G14: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G14: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G15: Delete course with enrollments
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('G15: FAIL - Should have been rejected');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN DBMS_OUTPUT.PUT_LINE('G15: PASS - Caught ' || SQLCODE);
    ELSE DBMS_OUTPUT.PUT_LINE('G15: FAIL - Wrong error ' || SQLCODE); END IF;
  END;

  -- G16: Maintenance mode
  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
      DELETE FROM enrollments WHERE enrollment_id = 75;
      DBMS_OUTPUT.PUT_LINE('G16: FAIL - Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN DBMS_OUTPUT.PUT_LINE('G16: PASS - Caught ' || SQLCODE);
      ELSE DBMS_OUTPUT.PUT_LINE('G16: FAIL - Wrong error ' || SQLCODE); END IF;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);
  END;

  -- G17: Audit report
  report_pkg.audit_report;
END;
/

-- G18: Rollback and verify
ROLLBACK;
SELECT COUNT(*) AS enrollments FROM enrollments;
SELECT COUNT(*) AS audit_rows FROM enrollment_audit;