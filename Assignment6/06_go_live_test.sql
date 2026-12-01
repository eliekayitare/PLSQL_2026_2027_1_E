-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Phase 5: Go-Live test (plain SQL, one transaction, ROLLBACK at the end)
-- Author: Jarwin Worquie Monboe | ID: 26233
-- =========================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_start     TIMESTAMP := SYSTIMESTAMP;
    v_snap_before VARCHAR2(400);
    v_snap_after  VARCHAR2(400);
    v_rows      NUMBER;
    v_n         NUMBER;
    v_n2        NUMBER;
    v_id        NUMBER;
    v_g5        NUMBER;     -- enrollment created in G5
    v_fn        students.first_name%TYPE;
    v_ln        students.last_name%TYPE;
    v_em        students.email%TYPE;
    v_st        students.status%TYPE;
    v_sc        enrollments.score%TYPE;
    v_gr        enrollments.grade%TYPE;
    v_dt        enrollments.enrollment_date%TYPE;
    v_i NUMBER; v_u NUMBER; v_d NUMBER;

    -- A fingerprint of the data, taken before and after the test
    FUNCTION snapshot RETURN VARCHAR2 IS
        v_s  NUMBER; v_e NUMBER; v_sum NUMBER; v_act NUMBER; v_a NUMBER; v_max NUMBER; v_st VARCHAR2(30);
        v_cl NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_s FROM students;
        SELECT COUNT(*), NVL(SUM(score), 0) INTO v_e, v_sum FROM enrollments;
        SELECT COUNT(*) INTO v_act FROM enrollments WHERE status = 'Active';
        SELECT COUNT(*) INTO v_a FROM enrollment_audit WHERE changed_at >= v_start;
        SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
        SELECT status INTO v_st FROM students WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_cl FROM courses;
        RETURN 'students=' || v_s || ' enrollments=' || v_e || ' score_sum=' || v_sum ||
               ' active=' || v_act || ' audit_rows=' || v_a || ' courses=' || v_cl ||
               ' max115=' || v_max || ' status1049=' || v_st;
    END snapshot;

    -- Mismatch count = the Phase 0 grade-mismatch query as a COUNT
    FUNCTION mismatches RETURN NUMBER IS
        v_c NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_c
        FROM (SELECT e.grade AS stored_grade,
                     CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
                          WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D'
                          ELSE 'F' END AS correct_grade
              FROM enrollments e WHERE e.score IS NOT NULL)
        WHERE stored_grade IS NULL OR stored_grade <> correct_grade;
        RETURN v_c;
    END mismatches;
BEGIN
    trg_support_pkg.set_maintenance_mode(FALSE);
    v_snap_before := snapshot;
    DBMS_OUTPUT.PUT_LINE('BEFORE: ' || v_snap_before);
    DBMS_OUTPUT.PUT_LINE('Mismatches before G1: ' || mismatches);
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');

    -- G1 -------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;
        DBMS_OUTPUT.PUT_LINE('G1: ' || v_rows || ' rows updated; mismatches now = ' || mismatches ||
            CASE WHEN mismatches = 0 THEN ' -> PASS' ELSE ' -> FAIL' END);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1: FAIL ' || SQLERRM);
    END;

    -- G2 -------------------------------------------------------------
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');
        SELECT first_name, last_name, email, status INTO v_fn, v_ln, v_em, v_st
        FROM students WHERE student_id = v_id;
        DBMS_OUTPUT.PUT_LINE('G2: stored as ' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st ||
            CASE WHEN v_fn = 'Jane' AND v_ln = 'Doe' AND v_em = 'jane.doe@email.com' AND v_st = 'Active'
                 THEN ' -> PASS' ELSE ' -> FAIL' END);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2: FAIL ' || SQLERRM);
    END;

    -- G3 -------------------------------------------------------------
    BEGIN
        SELECT MAX(student_id) + 1 INTO v_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_id, 'Bad', 'Email', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G4 -------------------------------------------------------------
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G5 -------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103)
        RETURNING enrollment_id INTO v_g5;
        SELECT enrollment_date, status INTO v_dt, v_st FROM enrollments WHERE enrollment_id = v_g5;
        DBMS_OUTPUT.PUT_LINE('G5: enrollment ' || v_g5 || ' date ' || TO_CHAR(v_dt, 'YYYY-MM-DD') ||
            ' status ' || v_st ||
            CASE WHEN TRUNC(v_dt) = TRUNC(SYSDATE) AND v_st = 'Active' THEN ' -> PASS' ELSE ' -> FAIL' END);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5: FAIL ' || SQLERRM);
    END;

    -- G6 -------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G7 (the cascade trigger prints its own line first) -----------------
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_n FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
        DBMS_OUTPUT.PUT_LINE('G7: Dropped enrollments of student 1049 = ' || v_n ||
            CASE WHEN v_n >= 1 THEN ' -> PASS (expected 1)' ELSE ' -> FAIL' END);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7: FAIL ' || SQLERRM);
    END;

    -- G8 -------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G9 -------------------------------------------------------------
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        SELECT COUNT(*) INTO v_n FROM enrollments WHERE course_id = 115 AND status = 'Active';
        DBMS_OUTPUT.PUT_LINE('G9: PASS - max_students set to 3 (course 115 has ' || v_n || ' Active enrollments)');
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9: FAIL ' || SQLERRM);
    END;

    -- G10 ------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                SELECT COUNT(*) INTO v_n FROM enrollments WHERE student_id = 1020 AND course_id = 115;
                DBMS_OUTPUT.PUT_LINE('G10: PASS ' || SQLERRM || ' | rows for 1020/115 after the error = ' || v_n);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G11 ------------------------------------------------------------
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G12 ------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5;
        SELECT score, grade INTO v_sc, v_gr FROM enrollments WHERE enrollment_id = v_g5;
        DBMS_OUTPUT.PUT_LINE('G12: stored score ' || v_sc || ', grade ' || v_gr ||
            CASE WHEN v_sc = 87.5 AND v_gr = 'B' THEN ' -> PASS' ELSE ' -> FAIL' END);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12: FAIL ' || SQLERRM);
    END;

    -- G13 ------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G14 ------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G15 ------------------------------------------------------------
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G16 ------------------------------------------------------------
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            -- the flag lives in the package, so switch it off before anything else
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16: PASS ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16: FAIL ' || SQLERRM);
            END IF;
    END;

    -- G17 ------------------------------------------------------------
    BEGIN
        SELECT NVL(SUM(CASE action WHEN 'I' THEN 1 ELSE 0 END), 0),
               NVL(SUM(CASE action WHEN 'U' THEN 1 ELSE 0 END), 0),
               NVL(SUM(CASE action WHEN 'D' THEN 1 ELSE 0 END), 0)
        INTO   v_i, v_u, v_d
        FROM   enrollment_audit
        WHERE  changed_at >= v_start;
        DBMS_OUTPUT.PUT_LINE('G17: I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d ||
            CASE WHEN v_i = 1 AND v_u = 73 AND v_d = 0 THEN ' -> PASS' ELSE ' -> differs from expected 1 / 73 / 0' END);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G17: FAIL ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
    report_pkg.audit_report(v_start);

    -- Undo everything and prove the data is back to its original state
    ROLLBACK;
    v_snap_after := snapshot;
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('BEFORE: ' || v_snap_before);
    DBMS_OUTPUT.PUT_LINE('AFTER : ' || v_snap_after);
    DBMS_OUTPUT.PUT_LINE('Data restored after ROLLBACK: ' ||
        CASE WHEN v_snap_before = v_snap_after THEN 'YES' ELSE 'NO' END);
    DBMS_OUTPUT.PUT_LINE('Mismatches after ROLLBACK (same as before G1): ' || mismatches);
END;
/

-- Proof with plain SQL after the ROLLBACK
SELECT COUNT(*) AS jane_doe_rows FROM students WHERE email = 'jane.doe@email.com';
SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS enrollment_75_rows FROM enrollments WHERE enrollment_id = 75;
