-- ===========================================================
-- Script : 06_go_live_test.sql (Project 6 - Phase 5.1)
-- Purpose: attacks the tables with PLAIN SQL (not registrar_pkg)
--          to prove R1-R11 hold; one transaction, then ROLLBACK
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

PROMPT === Before the test ===
SELECT COUNT(*) AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS students_before    FROM students;
SELECT max_students AS course_115_max_before FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS audit_rows_before  FROM enrollment_audit;

DECLARE
  v_start  TIMESTAMP := SYSTIMESTAMP;
  v_n      NUMBER;
  v_m      NUMBER;
  v_sid    students.student_id%TYPE;
  v_first  students.first_name%TYPE;
  v_last   students.last_name%TYPE;
  v_email  students.email%TYPE;
  v_status students.status%TYPE;
  v_enr    enrollments.enrollment_id%TYPE;
  v_date   enrollments.enrollment_date%TYPE;
  v_estat  enrollments.status%TYPE;
  v_score  enrollments.score%TYPE;
  v_grade  enrollments.grade%TYPE;

  PROCEDURE say(p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_text);
  END say;
BEGIN
  trg_support_pkg.set_maintenance_mode(FALSE);   -- start from a known state

  -- ---------- G1: SET score = score re-derives every grade (R5) ----------
  BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_n := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_m
      FROM enrollments e
     WHERE e.score IS NOT NULL
       AND NVL(e.grade, '-') <> CASE WHEN e.score >= 90 THEN 'A'
                                     WHEN e.score >= 80 THEN 'B'
                                     WHEN e.score >= 70 THEN 'C'
                                     WHEN e.score >= 60 THEN 'D'
                                     ELSE 'F' END;
    say('G1  | ' || CASE WHEN v_m = 0 THEN 'PASS' ELSE 'FAIL' END
        || ' | ' || v_n || ' rows updated, ' || v_m || ' grade mismatches left');
  EXCEPTION
    WHEN OTHERS THEN say('G1  | FAIL | ' || SQLERRM);
  END;

  -- ---------- G2: messy new student is cleaned (R1) ----------
  SELECT MAX(student_id) + 1 INTO v_sid FROM students;
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_sid, ' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name, last_name, email, status
      INTO v_first, v_last, v_email, v_status
      FROM students WHERE student_id = v_sid;
    say('G2  | ' || CASE WHEN v_first = 'Jane' AND v_last = 'Doe'
                          AND v_email = 'jane.doe@email.com'
                          AND v_status = 'Active' THEN 'PASS' ELSE 'FAIL' END
        || ' | stored as ' || v_first || ' / ' || v_last || ' / '
        || v_email || ' / ' || v_status);
  EXCEPTION
    WHEN OTHERS THEN say('G2  | FAIL | ' || SQLERRM);
  END;

  -- ---------- G3: invalid e-mail (R1) ----------
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_sid + 1, 'John', 'Doe', 'jane.doe-at-email');
    say('G3  | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
        say('G3  | PASS | ' || SQLERRM);
      ELSE
        say('G3  | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G4: invalid status (R1) ----------
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    say('G4  | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
        say('G4  | PASS | ' || SQLERRM);
      ELSE
        say('G4  | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G5: defaults for date and status (R2) ----------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103);
    SELECT enrollment_id, enrollment_date, status
      INTO v_enr, v_date, v_estat
      FROM enrollments WHERE student_id = 1010 AND course_id = 103;
    say('G5  | ' || CASE WHEN TRUNC(v_date) = TRUNC(SYSDATE)
                          AND v_estat = 'Active' THEN 'PASS' ELSE 'FAIL' END
        || ' | enrollment ' || v_enr || ', date ' || TO_CHAR(v_date, 'YYYY-MM-DD')
        || ', status ' || v_estat);
  EXCEPTION
    WHEN OTHERS THEN say('G5  | FAIL | ' || SQLERRM);
  END;

  -- ---------- G6: GPA too low for 500-level (R11) ----------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    say('G6  | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
        say('G6  | PASS | ' || SQLERRM);
      ELSE
        say('G6  | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G7: cascade when a student stops being Active (R8) ----------
  BEGIN
    SELECT COUNT(*) INTO v_n FROM enrollments
     WHERE student_id = 1049 AND status = 'Active';
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_m FROM enrollments
     WHERE student_id = 1049 AND status = 'Active';
    say('G7  | ' || CASE WHEN v_m = 0 THEN 'PASS' ELSE 'FAIL' END
        || ' | Active enrollments before ' || v_n || ', after ' || v_m);
  EXCEPTION
    WHEN OTHERS THEN say('G7  | FAIL | ' || SQLERRM);
  END;

  -- ---------- G8: student not active (R3) ----------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1049, 105);
    say('G8  | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
        say('G8  | PASS | ' || SQLERRM);
      ELSE
        say('G8  | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G9: lower capacity to exactly the Active count (R9) ----------
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    say('G9  | PASS | course 115 max_students set to 3');
  EXCEPTION
    WHEN OTHERS THEN say('G9  | FAIL | ' || SQLERRM);
  END;

  -- ---------- G10: course full, insert undone (R4) ----------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    say('G10 | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      SELECT COUNT(*) INTO v_n FROM enrollments
       WHERE course_id = 115 AND status = 'Active';
      IF SQLCODE = trg_support_pkg.c_err_course_full THEN
        say('G10 | PASS | ' || SQLERRM || ' | Active in 115 now: ' || v_n);
      ELSE
        say('G10 | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G11: capacity below Active count (R9) ----------
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    say('G11 | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
        say('G11 | PASS | ' || SQLERRM);
      ELSE
        say('G11 | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G12: score rounded, grade derived (R5) ----------
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_enr;
    SELECT score, grade INTO v_score, v_grade
      FROM enrollments WHERE enrollment_id = v_enr;
    say('G12 | ' || CASE WHEN v_score = 87.5 AND v_grade = 'B' THEN 'PASS' ELSE 'FAIL' END
        || ' | enrollment ' || v_enr || ' stored as ' || v_score || ' (' || v_grade || ')');
  EXCEPTION
    WHEN OTHERS THEN say('G12 | FAIL | ' || SQLERRM);
  END;

  -- ---------- G13: score out of range (R5) ----------
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    say('G13 | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
        say('G13 | PASS | ' || SQLERRM);
      ELSE
        say('G13 | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G14: grade changed on its own (R6) ----------
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    say('G14 | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
        say('G14 | PASS | ' || SQLERRM);
      ELSE
        say('G14 | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G15: delete a course in use (R9) ----------
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    say('G15 | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
        say('G15 | PASS | ' || SQLERRM);
      ELSE
        say('G15 | FAIL | ' || SQLERRM);
      END IF;
  END;

  -- ---------- G16: maintenance mode blocks changes (R10) ----------
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = 75;
    say('G16 | FAIL | no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
        say('G16 | PASS | ' || SQLERRM);
      ELSE
        say('G16 | FAIL | ' || SQLERRM);
      END IF;
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);

  -- ---------- G17: audit rows written by this run (R7) ----------
  say('G17 | audit rows by action:');
  FOR r IN (SELECT action, COUNT(*) AS cnt
              FROM enrollment_audit
             WHERE changed_at >= v_start
             GROUP BY action ORDER BY action)
  LOOP
    say('      ' || r.action || ' = ' || r.cnt);
  END LOOP;

  -- ---------- audit report for this run (Phase 4) ----------
  report_pkg.audit_report(v_start);
END;
/

-- ---------- G18: undo everything and prove it ----------
ROLLBACK;

PROMPT === After ROLLBACK (G18) ===
SELECT COUNT(*) AS enrollments_after FROM enrollments;
SELECT COUNT(*) AS students_after    FROM students;
SELECT max_students AS course_115_max_after FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS audit_rows_after  FROM enrollment_audit;