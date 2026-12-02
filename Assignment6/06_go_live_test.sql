-- ===========================================
-- SCRIPT  : 06_go_live_test.sql
-- Purpose : Phase 5.1 - Go-Live test G1-G18 with plain SQL,
--           in one transaction, then ROLLBACK
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

VARIABLE v_start      VARCHAR2(40)
VARIABLE v_enr_before NUMBER
VARIABLE v_stu_before NUMBER
VARIABLE v_aud_before NUMBER
VARIABLE v_max_before NUMBER

BEGIN
  :v_start := TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF6');
  SELECT COUNT(*) INTO :v_enr_before FROM enrollments;
  SELECT COUNT(*) INTO :v_stu_before FROM students;
  SELECT COUNT(*) INTO :v_aud_before FROM enrollment_audit;
  SELECT max_students INTO :v_max_before FROM courses WHERE course_id = 115;
END;
/

PRINT v_enr_before
PRINT v_stu_before
PRINT v_aud_before
PRINT v_max_before

PROMPT ===== G1 - G17 (one transaction) =====
DECLARE
  v_count    NUMBER;
  v_id       NUMBER;
  v_g5_id    NUMBER;
  v_first    students.first_name%TYPE;
  v_last     students.last_name%TYPE;
  v_email    students.email%TYPE;
  v_status   students.status%TYPE;
  v_date     enrollments.enrollment_date%TYPE;
  v_estatus  enrollments.status%TYPE;
  v_score    enrollments.score%TYPE;
  v_grade    enrollments.grade%TYPE;

  PROCEDURE result(p_test IN VARCHAR2, p_ok IN BOOLEAN, p_info IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || ': ' || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END || ' - ' || p_info);
  END result;
BEGIN
  BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_count := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_id
    FROM enrollments
    WHERE score IS NOT NULL
      AND NVL(grade, '-') <> CASE
                               WHEN score >= 90 THEN 'A'
                               WHEN score >= 80 THEN 'B'
                               WHEN score >= 70 THEN 'C'
                               WHEN score >= 60 THEN 'D'
                               ELSE 'F'
                             END;
    result('G1', v_id = 0, v_count || ' rows updated, grade mismatches now ' || v_id);
  EXCEPTION
    WHEN OTHERS THEN result('G1', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT MAX(student_id) + 1 INTO v_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email, enrollment_date)
    VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com', SYSDATE);
    SELECT first_name, last_name, email, status INTO v_first, v_last, v_email, v_status
    FROM students WHERE student_id = v_id;
    result('G2', v_first = 'Jane' AND v_last = 'Doe' AND v_email = 'jane.doe@email.com' AND v_status = 'Active',
           'student ' || v_id || ' stored as ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
  EXCEPTION
    WHEN OTHERS THEN result('G2', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT MAX(student_id) + 1 INTO v_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email, enrollment_date)
    VALUES (v_id, 'John', 'Doe', 'jane.doe-at-email', SYSDATE);
    result('G3', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
        result('G3', TRUE, SQLERRM);
      ELSE
        result('G3', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    result('G4', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
        result('G4', TRUE, SQLERRM);
      ELSE
        result('G4', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_id, 1010, 103);
    SELECT MAX(enrollment_id) INTO v_g5_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
    SELECT enrollment_date, status INTO v_date, v_estatus FROM enrollments WHERE enrollment_id = v_g5_id;
    result('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_estatus = 'Active',
           'enrollment ' || v_g5_id || ' inserted with date ' || TO_CHAR(v_date, 'YYYY-MM-DD') || ' and status ' || v_estatus);
  EXCEPTION
    WHEN OTHERS THEN result('G5', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_id, 1016, 110);
    result('G6', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
        result('G6', TRUE, SQLERRM);
      ELSE
        result('G6', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
    result('G7', v_count = 1, v_count || ' enrollment(s) of student 1049 now Dropped');
  EXCEPTION
    WHEN OTHERS THEN result('G7', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_id, 1049, 105);
    result('G8', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
        result('G8', TRUE, SQLERRM);
      ELSE
        result('G8', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = 115 AND status = 'Active';
    result('G9', TRUE, 'max_students = 3 allowed (' || v_count || ' Active enrollments)');
  EXCEPTION
    WHEN OTHERS THEN result('G9', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_id, 1020, 115);
    result('G10', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1020 AND course_id = 115;
      IF SQLCODE = trg_support_pkg.c_err_course_full THEN
        result('G10', v_count = 0, SQLERRM || ' | rows left for 1020 in 115: ' || v_count);
      ELSE
        result('G10', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    result('G11', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
        result('G11', TRUE, SQLERRM);
      ELSE
        result('G11', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    SELECT MAX(enrollment_id) INTO v_g5_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
    SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_g5_id;
    result('G12', v_score = 87.5 AND v_grade = 'B',
           'enrollment ' || v_g5_id || ' stored as ' || TO_CHAR(v_score, 'FM990.0') || ', grade ' || v_grade);
  EXCEPTION
    WHEN OTHERS THEN result('G12', FALSE, SQLERRM);
  END;

  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    result('G13', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
        result('G13', TRUE, SQLERRM);
      ELSE
        result('G13', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    result('G14', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
        result('G14', TRUE, SQLERRM);
      ELSE
        result('G14', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    result('G15', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
        result('G15', TRUE, SQLERRM);
      ELSE
        result('G15', FALSE, SQLERRM);
      END IF;
  END;

  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments WHERE enrollment_id = 75;
    trg_support_pkg.set_maintenance_mode(FALSE);
    result('G16', FALSE, 'no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      trg_support_pkg.set_maintenance_mode(FALSE);
      IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
        result('G16', TRUE, SQLERRM || ' | maintenance mode switched off again');
      ELSE
        result('G16', FALSE, SQLERRM);
      END IF;
  END;

  DBMS_OUTPUT.PUT_LINE('G17 : audit rows written in this run:');
  FOR r IN (SELECT action, COUNT(*) AS cnt
            FROM enrollment_audit
            WHERE changed_at >= TO_TIMESTAMP(:v_start, 'YYYY-MM-DD HH24:MI:SS.FF6')
            GROUP BY action
            ORDER BY action) LOOP
    DBMS_OUTPUT.PUT_LINE('      ' || r.action || ' = ' || r.cnt);
  END LOOP;

  report_pkg.audit_report(TO_TIMESTAMP(:v_start, 'YYYY-MM-DD HH24:MI:SS.FF6'));
END;
/

PROMPT ===== ROLLBACK =====
ROLLBACK;

PROMPT ===== G18 data is back to its original state =====
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments_now,
       :v_enr_before                                               AS enrollments_before,
       (SELECT COUNT(*) FROM students)                             AS students_now,
       :v_stu_before                                               AS students_before,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS course_115_max,
       :v_max_before                                               AS course_115_before,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows_now,
       :v_aud_before                                               AS audit_rows_before
FROM dual;

SELECT student_id, status FROM students WHERE student_id IN (1001, 1049);
