-- ===========================================
-- SCRIPT  : 06_go_live_test.sql
-- Phase   : 5.1 - Go-Live test with plain SQL, one transaction,
--           then ROLLBACK
-- Purpose : prove that rules R1 to R11 hold even when someone
--           bypasses registrar_pkg
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET AUTOCOMMIT OFF
SET LINESIZE 200
SET PAGESIZE 100

VARIABLE g_audit_start  NUMBER
VARIABLE g_enr_before   NUMBER
VARIABLE g_stu_before   NUMBER
VARIABLE g_max_115      NUMBER

PROMPT ===== Starting point =====

BEGIN
    SELECT NVL(MAX(audit_id), 0) INTO :g_audit_start FROM enrollment_audit;
    SELECT COUNT(*)              INTO :g_enr_before  FROM enrollments;
    SELECT COUNT(*)              INTO :g_stu_before  FROM students;
    SELECT max_students          INTO :g_max_115     FROM courses WHERE course_id = 115;
    trg_support_pkg.set_maintenance_mode(FALSE);

    DBMS_OUTPUT.PUT_LINE('Enrollments      : ' || :g_enr_before);
    DBMS_OUTPUT.PUT_LINE('Students         : ' || :g_stu_before);
    DBMS_OUTPUT.PUT_LINE('Course 115 seats : ' || :g_max_115);
    DBMS_OUTPUT.PUT_LINE('Last audit_id    : ' || :g_audit_start);
END;
/

PROMPT ===== Go-Live tests G1 to G17 =====

DECLARE
    v_test_start  TIMESTAMP := SYSTIMESTAMP;
    v_rows        PLS_INTEGER;
    v_count       PLS_INTEGER;
    v_new_student students.student_id%TYPE;
    v_g5_id       enrollments.enrollment_id%TYPE;
    v_first       students.first_name%TYPE;
    v_last        students.last_name%TYPE;
    v_email       students.email%TYPE;
    v_status      students.status%TYPE;
    v_date        enrollments.enrollment_date%TYPE;
    v_enr_status  enrollments.status%TYPE;
    v_score       enrollments.score%TYPE;
    v_grade       enrollments.grade%TYPE;
    v_code        courses.course_code%TYPE;
    v_err_code    PLS_INTEGER;
    v_err_text    VARCHAR2(4000);

    PROCEDURE show(p_test IN VARCHAR2, p_pass IN BOOLEAN, p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5)
                             || CASE WHEN p_pass THEN 'PASS' ELSE 'FAIL' END
                             || ' - ' || p_text);
    END show;
BEGIN
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments e
        WHERE  e.score IS NOT NULL
        AND    NVL(e.grade, '-') <> CASE
                                        WHEN e.score >= 90 THEN 'A'
                                        WHEN e.score >= 80 THEN 'B'
                                        WHEN e.score >= 70 THEN 'C'
                                        WHEN e.score >= 60 THEN 'D'
                                        ELSE 'F'
                                    END;

        show('G1', v_count = 0, v_rows || ' rows updated; grade mismatches now: ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN
            show('G1', FALSE, SQLERRM);
    END;

    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_student FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_status
        FROM   students
        WHERE  student_id = v_new_student;

        show('G2', v_first = 'Jane' AND v_last = 'Doe'
                   AND v_email = 'jane.doe@email.com' AND v_status = 'Active',
             'student ' || v_new_student || ' stored as ' || v_first || ' / ' || v_last
             || ' / ' || v_email || ' / ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN
            show('G2', FALSE, SQLERRM);
    END;

    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student + 1, 'Jane', 'Doe', 'jane.doe-at-email');
        show('G3', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                show('G3', TRUE, SQLERRM);
            ELSE
                show('G3', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        show('G4', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                show('G4', TRUE, SQLERRM);
            ELSE
                show('G4', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_id, 1010, 103);

        SELECT enrollment_date, status
        INTO   v_date, v_enr_status
        FROM   enrollments
        WHERE  enrollment_id = v_g5_id;

        show('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active',
             'enrollment ' || v_g5_id || ' inserted with date ' || TO_CHAR(v_date, 'YYYY-MM-DD')
             || ' and status ' || v_enr_status);
    EXCEPTION
        WHEN OTHERS THEN
            show('G5', FALSE, SQLERRM);
    END;

    BEGIN
        SELECT course_code INTO v_code FROM courses WHERE course_id = 110;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_id + 1, 1016, 110);
        show('G6', FALSE, 'no error was raised for ' || v_code);
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                show('G6', TRUE, SQLERRM);
            ELSE
                show('G6', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  student_id = 1049
        AND    status     = 'Dropped';

        show('G7', TRUE, v_count || ' enrollment(s) of student 1049 now Dropped');
    EXCEPTION
        WHEN OTHERS THEN
            show('G7', FALSE, SQLERRM);
    END;

    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_id + 1, 1049, 105);
        show('G8', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                show('G8', TRUE, SQLERRM);
            ELSE
                show('G8', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = 115 AND status = 'Active';
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        show('G9', TRUE, 'max_students set to 3 (' || v_count || ' Active enrollments)');
    EXCEPTION
        WHEN OTHERS THEN
            show('G9', FALSE, SQLERRM);
    END;

    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_id + 1, 1020, 115);
        show('G10', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            v_err_code := SQLCODE;
            v_err_text := SQLERRM;
            SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1020 AND course_id = 115;
            IF v_err_code = trg_support_pkg.c_err_course_full AND v_count = 0 THEN
                show('G10', TRUE, v_err_text || ' (insert undone, rows found: ' || v_count || ')');
            ELSE
                show('G10', FALSE, v_err_text || ' (rows found: ' || v_count || ')');
            END IF;
    END;

    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        show('G11', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                show('G11', TRUE, SQLERRM);
            ELSE
                show('G11', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;

        SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_g5_id;

        show('G12', v_score = 87.5 AND v_grade = 'B',
             'enrollment ' || v_g5_id || ' stored as ' || v_score || ', grade ' || v_grade);
    EXCEPTION
        WHEN OTHERS THEN
            show('G12', FALSE, SQLERRM);
    END;

    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        show('G13', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                show('G13', TRUE, SQLERRM);
            ELSE
                show('G13', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        show('G14', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                show('G14', TRUE, SQLERRM);
            ELSE
                show('G14', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        show('G15', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                show('G15', TRUE, SQLERRM);
            ELSE
                show('G15', FALSE, SQLERRM);
            END IF;
    END;

    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        show('G16', FALSE, 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            v_err_code := SQLCODE;
            v_err_text := SQLERRM;
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF v_err_code = trg_support_pkg.c_err_maintenance_mode THEN
                show('G16', TRUE, v_err_text || ' (maintenance mode switched off again)');
            ELSE
                show('G16', FALSE, v_err_text);
            END IF;
    END;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('G17  ENROLLMENT_AUDIT rows written by this run:');
        FOR r IN (SELECT action, COUNT(*) AS n
                  FROM   enrollment_audit
                  WHERE  audit_id > :g_audit_start
                  GROUP BY action
                  ORDER BY DECODE(action, 'I', 1, 'U', 2, 3)) LOOP
            DBMS_OUTPUT.PUT_LINE('     ' || r.action || ' = ' || r.n);
        END LOOP;
    END;

    DBMS_OUTPUT.PUT_LINE('---');
    report_pkg.audit_report(v_test_start);
END;
/

PROMPT ===== ROLLBACK: undo every change made by the test =====

ROLLBACK;

PROMPT ===== G18: after ROLLBACK =====

SELECT COUNT(*) AS enrollments_now, :g_enr_before AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS students_now,    :g_stu_before AS students_before    FROM students;
SELECT course_id, max_students FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS audit_rows_from_test FROM enrollment_audit WHERE audit_id > :g_audit_start;
SELECT student_id, status FROM students WHERE student_id IN (1001, 1049) ORDER BY student_id;