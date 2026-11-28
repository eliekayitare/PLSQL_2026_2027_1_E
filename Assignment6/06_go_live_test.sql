-- ===========================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data - Triggers
-- File   : 06_go_live_test.sql  (Phase 5)
-- Author : Kavumbagu Nicolas | ID: 28289
-- All tests use plain SQL and run in one transaction, ROLLBACK at the end.
-- ===========================================

-- G1

SET SERVEROUTPUT ON

BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    DBMS_OUTPUT.PUT_LINE('G1: ' || SQL%ROWCOUNT || ' rows updated');
END;
/

-- G1: the grade-mismatch query from Phase 0, run again
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            ELSE 'F'
       END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '-') <> CASE WHEN e.score >= 90 THEN 'A'
                                 WHEN e.score >= 80 THEN 'B'
                                 WHEN e.score >= 70 THEN 'C'
                                 WHEN e.score >= 60 THEN 'D'
                                 ELSE 'F'
                            END
ORDER BY e.enrollment_id;

-- G2
DECLARE
    v_id  students.student_id%TYPE;
    v_row VARCHAR2(200);
BEGIN
    SELECT MAX(student_id) + 1 INTO v_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name || ' / ' || last_name || ' / ' || email || ' / ' || status
    INTO   v_row
    FROM   students
    WHERE  student_id = v_id;
    DBMS_OUTPUT.PUT_LINE('G2: stored as ' || v_row);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
END;
/

-- G3
DECLARE
    v_id students.student_id%TYPE;
BEGIN
    SELECT MAX(student_id) + 1 INTO v_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id, 'Jane', 'Doe', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE('G3 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G4
BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('G4 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G5
DECLARE
    v_id     enrollments.enrollment_id%TYPE;
    v_date   enrollments.enrollment_date%TYPE;
    v_status enrollments.status%TYPE;
BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1010, 103);
    SELECT enrollment_date, status INTO v_date, v_status
    FROM   enrollments
    WHERE  enrollment_id = v_id;
    DBMS_OUTPUT.PUT_LINE('G5: enrollment ' || v_id || ' inserted with date ' ||
                         TO_CHAR(v_date, 'DD-MON-YYYY') || ' and status ' || v_status);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
END;
/

-- G6
DECLARE
    v_id enrollments.enrollment_id%TYPE;
BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1016, 110);
    DBMS_OUTPUT.PUT_LINE('G6 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G7
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('G7: ' || SQL%ROWCOUNT || ' student row(s) updated');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
END;
/

-- G8
DECLARE
    v_id enrollments.enrollment_id%TYPE;
BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1049, 105);
    DBMS_OUTPUT.PUT_LINE('G8 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G9
BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G9: ' || SQL%ROWCOUNT || ' course row(s) updated');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
END;
/

-- G10
DECLARE
    v_id enrollments.enrollment_id%TYPE;
BEGIN
    SELECT MAX(enrollment_id) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1020, 115);
    DBMS_OUTPUT.PUT_LINE('G10 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G11
BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G11 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G12 (the enrollment created in G5 is found with SQL)
DECLARE
    v_id    enrollments.enrollment_id%TYPE;
    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    SELECT MAX(enrollment_id) INTO v_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id = 103;
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;
    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments
    WHERE  enrollment_id = v_id;
    DBMS_OUTPUT.PUT_LINE('G12: enrollment ' || v_id || ' stored as score ' || v_score || ', grade ' || v_grade);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
END;
/

-- G13
BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G13 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G14
BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G14 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G15
BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('G15 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- G16
DECLARE
    v_code PLS_INTEGER;
    v_msg  VARCHAR2(500);
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments WHERE enrollment_id = 75;
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('G16 FAIL: no error raised');
EXCEPTION
    WHEN OTHERS THEN
        v_code := SQLCODE;
        v_msg  := SQLERRM;
        trg_support_pkg.set_maintenance_mode(FALSE);
        IF v_code = trg_support_pkg.c_err_maintenance_mode THEN
            DBMS_OUTPUT.PUT_LINE('G16 PASS: ' || v_msg);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || v_msg);
        END IF;
END;
/

-- G17
SELECT action, COUNT(*) AS audit_rows
FROM   enrollment_audit
GROUP  BY action
ORDER  BY action;

-- audit report before the end of the transaction
BEGIN
    report_pkg.audit_report;
END;
/

ROLLBACK;

-- G18
SELECT (SELECT COUNT(*) FROM enrollments)       AS enrollments,
       (SELECT COUNT(*) FROM students)          AS students,
       (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)  AS audit_rows
FROM   dual;
