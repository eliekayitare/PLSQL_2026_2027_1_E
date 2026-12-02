-- ===========================================
-- SCRIPT  : 06_go_live_test.sql
-- Purpose : Phase 5.1 Go-Live test (G1-G18) with plain
--           INSERT / UPDATE / DELETE, one transaction,
--           audit report, then ROLLBACK and proof
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET PAGESIZE 100;
SET LINESIZE 160;

DECLARE
    v_start      TIMESTAMP := SYSTIMESTAMP;
    v_rows       PLS_INTEGER;
    v_count      PLS_INTEGER;
    v_new_id     NUMBER;
    v_g5_id      enrollments.enrollment_id%TYPE;
    v_first      students.first_name%TYPE;
    v_last       students.last_name%TYPE;
    v_email      students.email%TYPE;
    v_status     students.status%TYPE;
    v_date       enrollments.enrollment_date%TYPE;
    v_score      enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;

    PROCEDURE expect_error(p_test IN VARCHAR2, p_expected IN PLS_INTEGER) IS
    BEGIN
        IF SQLCODE = p_expected THEN
            DBMS_OUTPUT.PUT_LINE(p_test || ' PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE(p_test || ' FAIL: ' || SQLERRM);
        END IF;
    END expect_error;

    PROCEDURE result(p_test IN VARCHAR2, p_ok IN BOOLEAN, p_detail IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_test || CASE WHEN p_ok THEN ' PASS: ' ELSE ' FAIL: ' END || p_detail);
    END result;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Go-Live test started at ' || TO_CHAR(v_start, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------');

    -- G1
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE score IS NOT NULL
           AND NVL(grade, '-') <> CASE
                                      WHEN score >= 90 THEN 'A'
                                      WHEN score >= 80 THEN 'B'
                                      WHEN score >= 70 THEN 'C'
                                      WHEN score >= 60 THEN 'D'
                                      ELSE 'F'
                                  END;

        result('G1 ', v_count = 0, v_rows || ' rows updated, grade mismatches now ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1  FAIL: ' || SQLERRM);
    END;

    -- G2
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
          INTO v_first, v_last, v_email, v_status
          FROM students
         WHERE student_id = v_new_id;

        result('G2 ', v_first = 'Jane' AND v_last = 'Doe'
                      AND v_email = 'jane.doe@email.com' AND v_status = 'Active',
               'student ' || v_new_id || ' stored as ' || v_first || ' / ' || v_last ||
               ' / ' || v_email || ' / ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2  FAIL: ' || SQLERRM);
    END;

    -- G3
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_id, 'Jane', 'Doe', 'jane.doe-at-email');

        DBMS_OUTPUT.PUT_LINE('G3  FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G3 ', trg_support_pkg.c_err_invalid_student);
    END;

    -- G4
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4  FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G4 ', trg_support_pkg.c_err_invalid_student);
    END;

    -- G5
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_id, 1010, 103);

        SELECT enrollment_date, status
          INTO v_date, v_status
          FROM enrollments
         WHERE enrollment_id = v_g5_id;

        result('G5 ', TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active',
               'enrollment ' || v_g5_id || ' inserted with date ' ||
               TO_CHAR(v_date, 'DD-MON-YYYY') || ' and status ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5  FAIL: ' || SQLERRM);
    END;

    -- G6
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_id, 1016, 110);

        DBMS_OUTPUT.PUT_LINE('G6  FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G6 ', trg_support_pkg.c_err_gpa_too_low);
    END;

    -- G7
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE student_id = 1049
           AND status     = 'Dropped';

        result('G7 ', v_count = 1, v_count || ' enrollment(s) of student 1049 now Dropped');
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7  FAIL: ' || SQLERRM);
    END;

    -- G8
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_id, 1049, 105);

        DBMS_OUTPUT.PUT_LINE('G8  FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G8 ', trg_support_pkg.c_err_student_not_active);
    END;

    -- G9
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;

        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE course_id = 115
           AND status    = 'Active';

        result('G9 ', v_count = 3, 'course 115 max_students set to 3 (allowed, ' ||
               v_count || ' Active enrollments)');
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9  FAIL: ' || SQLERRM);
    END;

    -- G10
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_id, 1020, 115);

        DBMS_OUTPUT.PUT_LINE('G10 FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('G10', trg_support_pkg.c_err_course_full);

            SELECT COUNT(*)
              INTO v_count
              FROM enrollments
             WHERE student_id = 1020
               AND course_id  = 115;

            DBMS_OUTPUT.PUT_LINE('    insert undone: ' || v_count || ' row(s) for student 1020 in course 115');
    END;

    -- G11
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G11', trg_support_pkg.c_err_capacity_too_low);
    END;

    -- G12
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;

        SELECT score, grade
          INTO v_score, v_grade
          FROM enrollments
         WHERE enrollment_id = v_g5_id;

        result('G12', v_score = 87.5 AND v_grade = 'B',
               'enrollment ' || v_g5_id || ' stored as ' || v_score || ', grade ' || v_grade);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- G13
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G13', trg_support_pkg.c_err_invalid_score);
    END;

    -- G14
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G14', trg_support_pkg.c_err_grade_change);
    END;

    -- G15
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G15', trg_support_pkg.c_err_course_in_use);
    END;

    -- G16
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        DBMS_OUTPUT.PUT_LINE('G16 FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect_error('G16', trg_support_pkg.c_err_maintenance_mode);
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);

    -- G17
    DBMS_OUTPUT.PUT_LINE('G17 audit rows for this run:');
    FOR r IN (SELECT action, COUNT(*) AS cnt
                FROM enrollment_audit
               WHERE changed_at >= v_start
               GROUP BY action
               ORDER BY action)
    LOOP
        DBMS_OUTPUT.PUT_LINE('    ' || r.action || ' = ' || r.cnt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------');
    report_pkg.audit_report(v_start);
END;
/

ROLLBACK;

-- G18: proof that the data is back to its original state
SELECT (SELECT COUNT(*) FROM enrollments)                             AS enrollments,
       (SELECT COUNT(*) FROM students)                                AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)       AS course_115_seats,
       (SELECT status FROM students WHERE student_id = 1049)          AS student_1049,
       (SELECT COUNT(*) FROM enrollment_audit)                        AS audit_rows
  FROM dual;
