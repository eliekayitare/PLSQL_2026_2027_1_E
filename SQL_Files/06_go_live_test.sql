-- ===========================================
-- FILE    : 06_go_live_test.sql
-- Purpose : Phase 5.1 - Go-Live test with plain SQL only,
--           one transaction, ends with ROLLBACK
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
SET SERVEROUTPUT ON
SET ECHO ON

DECLARE
    v_test_start TIMESTAMP := SYSTIMESTAMP;
    v_audit_max  NUMBER;          -- highest audit_id before the test
    v_graded     NUMBER;          -- G1: graded rows before the update
    v_rows       NUMBER;          -- G1: rows updated
    v_mismatch   NUMBER;          -- G1: grade mismatches after
    v_sid        students.student_id%TYPE;
    v_first      students.first_name%TYPE;
    v_last       students.last_name%TYPE;
    v_email      students.email%TYPE;
    v_stat       students.status%TYPE;
    v_g5_id      enrollments.enrollment_id%TYPE;
    v_date       enrollments.enrollment_date%TYPE;
    v_score      enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;
    v_dropped    NUMBER;          -- G7
    v_active     NUMBER;
    v_max        courses.max_students%TYPE;
    v_cnt        NUMBER;
    v_i NUMBER; v_u NUMBER; v_d NUMBER;
    v_code       NUMBER;          -- SQLCODE saved before more SQL runs
    v_err        VARCHAR2(512);   -- SQLERRM saved the same way
BEGIN
    SELECT NVL(MAX(audit_id), 0) INTO v_audit_max FROM enrollment_audit;

    -- ---------------- G1: re-save every score ----------------
    BEGIN
        SELECT COUNT(*) INTO v_graded
        FROM   enrollments WHERE score IS NOT NULL;

        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;

        -- same grade-mismatch test as Phase 0 query 0.2a
        SELECT COUNT(*) INTO v_mismatch
        FROM   enrollments
        WHERE  score IS NOT NULL
        AND    NVL(grade, '-') <> CASE
                                      WHEN score >= 90 THEN 'A'
                                      WHEN score >= 80 THEN 'B'
                                      WHEN score >= 70 THEN 'C'
                                      WHEN score >= 60 THEN 'D'
                                      ELSE 'F'
                                  END;

        IF v_rows = v_graded AND v_mismatch = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1  PASS: ' || v_rows
                || ' rows updated, grade mismatches now ' || v_mismatch);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1  FAIL: ' || v_rows
                || ' rows updated, grade mismatches now ' || v_mismatch);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G1  FAIL: ' || SQLERRM);
    END;

    -- ---------------- G2: messy student is cleaned ----------------
    BEGIN
        SELECT MAX(student_id) + 1 INTO v_sid FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_sid, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_stat
        FROM   students WHERE student_id = v_sid;

        IF v_first = 'Jane' AND v_last = 'Doe'
           AND v_email = 'jane.doe@email.com' AND v_stat = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2  PASS: stored as ' || v_first || ' / '
                || v_last || ' / ' || v_email || ' / ' || v_stat);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2  FAIL: stored as ' || v_first || ' / '
                || v_last || ' / ' || v_email || ' / ' || v_stat);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G2  FAIL: ' || SQLERRM);
    END;

    -- ---------------- G3: invalid e-mail ----------------
    BEGIN
        SELECT MAX(student_id) + 1 INTO v_sid FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_sid, 'Jane', 'Doe', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3  FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3  PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3  FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G4: invalid status ----------------
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4  FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4  PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4  FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G5: enrollment without date or status ----------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103);

        -- find the new row with SQL (never type the ID)
        SELECT enrollment_id, enrollment_date, status
        INTO   v_g5_id, v_date, v_stat
        FROM   enrollments
        WHERE  student_id = 1010 AND course_id = 103;

        IF TRUNC(v_date) = TRUNC(SYSDATE) AND v_stat = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5  PASS: enrollment ' || v_g5_id || ' on '
                || TO_CHAR(v_date, 'DD-MON-YYYY') || ', status ' || v_stat);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5  FAIL: ' || TO_CHAR(v_date, 'DD-MON-YYYY')
                || ' / ' || v_stat);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G5  FAIL: ' || SQLERRM);
    END;

    -- ---------------- G6: GPA too low for CS501 ----------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6  FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6  PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6  FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G7: suspension cascades ----------------
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

        SELECT COUNT(CASE WHEN status = 'Dropped' THEN 1 END),
               COUNT(CASE WHEN status = 'Active'  THEN 1 END)
        INTO   v_dropped, v_active
        FROM   enrollments WHERE student_id = 1049;

        IF v_dropped > 0 AND v_active = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G7  PASS: ' || v_dropped
                || ' enrollment(s) set to Dropped');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7  FAIL: dropped ' || v_dropped
                || ', still active ' || v_active);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G7  FAIL: ' || SQLERRM);
    END;

    -- ---------------- G8: suspended student cannot enroll ----------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8  FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8  PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8  FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G9: ENG101 down to 3 seats ----------------
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G9  PASS: max_students of course 115 is now '
            || v_max);
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G9  FAIL: ' || SQLERRM);
    END;

    -- ---------------- G10: one student too many ----------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10 FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        v_code := SQLCODE;   -- save them before running another query
        v_err  := SQLERRM;
        -- the insert must also be undone
        SELECT COUNT(*) INTO v_cnt
        FROM   enrollments WHERE student_id = 1020 AND course_id = 115;
        IF v_code = trg_support_pkg.c_err_course_full AND v_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G10 PASS: ' || v_err
                || ' (rows left: ' || v_cnt || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || v_err
                || ' (rows left: ' || v_cnt || ')');
        END IF;
    END;

    -- ---------------- G11: capacity below Active count ----------------
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G12: score of the G5 enrollment ----------------
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
        SELECT score, grade INTO v_score, v_grade
        FROM   enrollments WHERE enrollment_id = v_g5_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12 PASS: stored as ' || v_score
                || ', grade ' || v_grade);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: stored as ' || v_score
                || ', grade ' || v_grade);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- ---------------- G13: score out of range ----------------
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G14: grade changed on its own ----------------
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G15: delete a course in use ----------------
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
        END IF;
    END;

    -- ---------------- G16: maintenance mode ----------------
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        DELETE FROM enrollments WHERE enrollment_id = 75;
        DBMS_OUTPUT.PUT_LINE('G16 FAIL: no error raised');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
            DBMS_OUTPUT.PUT_LINE('G16 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
        END IF;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);   -- always switch it off

    -- ---------------- G17: audit rows of this run ----------------
    SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
           COUNT(CASE WHEN action = 'U' THEN 1 END),
           COUNT(CASE WHEN action = 'D' THEN 1 END)
    INTO   v_i, v_u, v_d
    FROM   enrollment_audit
    WHERE  audit_id > v_audit_max;

    -- expected: 1 insert (G5); updates = G1 rows + G7 drops + G12
    IF v_i = 1 AND v_u = v_rows + v_dropped + 1 AND v_d = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G17 PASS: I = ' || v_i || ', U = ' || v_u
            || ', D = ' || v_d);
    ELSE
        DBMS_OUTPUT.PUT_LINE('G17 FAIL: I = ' || v_i || ', U = ' || v_u
            || ', D = ' || v_d);
    END IF;

    -- audit report of this run, before the ROLLBACK
    DBMS_OUTPUT.PUT_LINE(' ');
    report_pkg.audit_report(v_test_start);
END;
/

-- ---------------- G18: undo everything and prove it ----------------
ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments)                        AS enrollments,
       (SELECT COUNT(*) FROM students)                           AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)  AS eng101_max,
       (SELECT COUNT(*) FROM enrollment_audit)                   AS audit_rows,
       (SELECT status FROM students WHERE student_id = 1049)     AS status_1049
FROM   dual;
