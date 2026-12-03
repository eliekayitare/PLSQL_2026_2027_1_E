-- =======================================================================
-- Assignment 6 - Phase 5: Go-Live Test (plain SQL only)
-- Author: Munyemana Umuhoza Delice Christella | ID: 28208
-- Everything runs in ONE transaction and ends with a ROLLBACK.
-- ======================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_pass            PLS_INTEGER := 0;
    v_fail            PLS_INTEGER := 0;

    -- Snapshot of the data before the test
    v_start           TIMESTAMP := SYSTIMESTAMP;
    v_enr_before      NUMBER;
    v_stu_before      NUMBER;
    v_max115_before   courses.max_students%TYPE;
    v_mismatch_before NUMBER;

    -- Working variables
    v_scored          NUMBER;
    v_g1_rows         NUMBER;
    v_g7_dropped      NUMBER;
    v_mismatch        NUMBER;
    v_student_id      students.student_id%TYPE;
    v_enr_id          enrollments.enrollment_id%TYPE;
    v_g5_id           enrollments.enrollment_id%TYPE;
    v_first           students.first_name%TYPE;
    v_last            students.last_name%TYPE;
    v_email           students.email%TYPE;
    v_status          students.status%TYPE;
    v_date            DATE;
    v_estatus         enrollments.status%TYPE;
    v_score           enrollments.score%TYPE;
    v_grade           enrollments.grade%TYPE;
    v_active_before   NUMBER;
    v_active_after    NUMBER;
    v_active115       NUMBER;
    v_cnt_before      NUMBER;
    v_cnt_after       NUMBER;
    v_code            NUMBER;
    v_msg             VARCHAR2(500);
    v_i               NUMBER;
    v_u               NUMBER;
    v_d               NUMBER;
    v_enr_after       NUMBER;
    v_stu_after       NUMBER;
    v_max115_after    courses.max_students%TYPE;
    v_audit_after     NUMBER;
    v_mismatch_after  NUMBER;

    PROCEDURE pass (p_test IN VARCHAR2, p_text IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        v_pass := v_pass + 1;
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5) || 'PASS  ' || SUBSTR(p_text, 1, 200));
    END pass;

    PROCEDURE fail (p_test IN VARCHAR2, p_text IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        v_fail := v_fail + 1;
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5) || 'FAIL  ' || SUBSTR(p_text, 1, 200));
    END fail;

   
    FUNCTION count_mismatches RETURN NUMBER IS
        v NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v
        FROM   enrollments e
        WHERE  e.score IS NOT NULL
        AND    (e.grade IS NULL OR e.grade <> CASE
                    WHEN e.score >= 90 THEN 'A'
                    WHEN e.score >= 80 THEN 'B'
                    WHEN e.score >= 70 THEN 'C'
                    WHEN e.score >= 60 THEN 'D'
                    ELSE 'F' END);
        RETURN v;
    END count_mismatches;

    FUNCTION next_enrollment_id RETURN NUMBER IS
        v NUMBER;
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v FROM enrollments;
        RETURN v;
    END next_enrollment_id;
BEGIN
   
    SELECT COUNT(*) INTO v_enr_before FROM enrollments;
    SELECT COUNT(*) INTO v_stu_before FROM students;
    SELECT max_students INTO v_max115_before FROM courses WHERE course_id = 115;
    v_mismatch_before := count_mismatches;
    DBMS_OUTPUT.PUT_LINE('Start: ' || v_enr_before || ' enrollments, ' || v_stu_before
                         || ' students, course 115 has ' || v_max115_before
                         || ' seats, ' || v_mismatch_before || ' grade mismatches');
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');

    -- G1: UPDATE score = score must repair every grade (R5)
    BEGIN
        SELECT COUNT(*) INTO v_scored FROM enrollments WHERE score IS NOT NULL;
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_g1_rows := SQL%ROWCOUNT;
        v_mismatch := count_mismatches;
        IF v_g1_rows = v_scored AND v_mismatch = 0 THEN
            pass('G1', v_g1_rows || ' rows updated, grade mismatches now ' || v_mismatch);
        ELSE
            fail('G1', v_g1_rows || ' rows updated, mismatches now ' || v_mismatch);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN fail('G1', SQLERRM);
    END;

    -- G2: messy student is cleaned (R1)
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_student_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_student_id, '  jane ', ' DOE', 'Jane.Doe@Email.com');
        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_status
        FROM   students WHERE student_id = v_student_id;
        IF v_first = 'Jane' AND v_last = 'Doe'
           AND v_email = 'jane.doe@email.com' AND v_status = 'Active' THEN
            pass('G2', 'stored ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
        ELSE
            fail('G2', 'stored ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN fail('G2', SQLERRM);
    END;

    -- G3: bad e-mail
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_student_id + 1, 'Jane', 'Doe', 'jane.doe-at-email');
        fail('G3', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                pass('G3', SQLERRM);
            ELSE
                fail('G3', SQLERRM);
            END IF;
    END;

    -- G4: invalid status
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        fail('G4', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                pass('G4', SQLERRM);
            ELSE
                fail('G4', SQLERRM);
            END IF;
    END;

    -- G5: defaults for date and status (R2)
    BEGIN
        v_g5_id := next_enrollment_id;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_id, 1010, 103);
        SELECT enrollment_date, status INTO v_date, v_estatus
        FROM   enrollments WHERE enrollment_id = v_g5_id;
        IF TRUNC(v_date) = TRUNC(SYSDATE) AND v_estatus = 'Active' THEN
            pass('G5', 'enrollment ' || v_g5_id || ' has date ' || TO_CHAR(v_date, 'YYYY-MM-DD')
                       || ' and status ' || v_estatus);
        ELSE
            fail('G5', 'date ' || TO_CHAR(v_date, 'YYYY-MM-DD') || ', status ' || v_estatus);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN fail('G5', SQLERRM);
    END;

    -- G6: GPA too low for a 500-level course (R11)
    BEGIN
        v_enr_id := next_enrollment_id;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1016, 110);
        fail('G6', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                pass('G6', SQLERRM);
            ELSE
                fail('G6', SQLERRM);
            END IF;
    END;

    -- G7: a student who is no longer Active loses the Active enrollments (R8)
    BEGIN
        SELECT COUNT(*) INTO v_active_before
        FROM enrollments WHERE student_id = 1049 AND status = 'Active';
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_active_after
        FROM enrollments WHERE student_id = 1049 AND status = 'Active';
        v_g7_dropped := v_active_before - v_active_after;
        IF v_g7_dropped = 1 AND v_active_after = 0 THEN
            pass('G7', v_g7_dropped || ' enrollment(s) set to Dropped');
        ELSE
            fail('G7', 'Active before ' || v_active_before || ', after ' || v_active_after);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN fail('G7', SQLERRM);
    END;

    -- G8: a Suspended student cannot enroll (R3)
    BEGIN
        v_enr_id := next_enrollment_id;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1049, 105);
        fail('G8', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                pass('G8', SQLERRM);
            ELSE
                fail('G8', SQLERRM);
            END IF;
    END;

    -- G9: capacity equal to the Active enrollments is allowed (R9)
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        SELECT COUNT(*) INTO v_active115
        FROM enrollments WHERE course_id = 115 AND status = 'Active';
        pass('G9', 'allowed, course 115 has ' || v_active115 || ' Active enrollment(s)');
    EXCEPTION
        WHEN OTHERS THEN fail('G9', SQLERRM);
    END;

    -- G10: the course is full, so the insert is refused and undone (R4)
    BEGIN
        SELECT COUNT(*) INTO v_cnt_before FROM enrollments;
        v_enr_id := next_enrollment_id;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1020, 115);
        fail('G10', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg  := SQLERRM;
            IF v_code = trg_support_pkg.c_err_course_full THEN
                SELECT COUNT(*) INTO v_cnt_after FROM enrollments;
                IF v_cnt_after = v_cnt_before THEN
                    pass('G10', v_msg || ' | insert undone');
                ELSE
                    fail('G10', 'error raised but the row was kept');
                END IF;
            ELSE
                fail('G10', v_msg);
            END IF;
    END;

    -- G11: capacity below the Active enrollments (R9)
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        fail('G11', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                pass('G11', SQLERRM);
            ELSE
                fail('G11', SQLERRM);
            END IF;
    END;

    -- G12: the score is rounded and the grade follows (R5)
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
        SELECT score, grade INTO v_score, v_grade
        FROM   enrollments WHERE enrollment_id = v_g5_id;
        IF v_score = 87.5 AND v_grade = 'B' THEN
            pass('G12', 'stored ' || v_score || ', grade ' || v_grade);
        ELSE
            fail('G12', 'stored ' || v_score || ', grade ' || v_grade);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN fail('G12', SQLERRM);
    END;

    -- G13: score out of range
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        fail('G13', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                pass('G13', SQLERRM);
            ELSE
                fail('G13', SQLERRM);
            END IF;
    END;

    -- G14: grade changed on its own (R6)
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        fail('G14', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                pass('G14', SQLERRM);
            ELSE
                fail('G14', SQLERRM);
            END IF;
    END;

    -- G15: course with enrollments cannot be deleted (R9)
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        fail('G15', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                pass('G15', SQLERRM);
            ELSE
                fail('G15', SQLERRM);
            END IF;
    END;

    -- G16: maintenance mode blocks the delete (R10)
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        fail('G16', 'no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            
            v_code := SQLCODE;
            v_msg  := SQLERRM;
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF v_code = trg_support_pkg.c_err_maintenance_mode THEN
                pass('G16', v_msg);
            ELSE
                fail('G16', v_msg);
            END IF;
    END;

    -- G17: audit rows written by this run (R7)
    BEGIN
        SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
               COUNT(CASE WHEN action = 'U' THEN 1 END),
               COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO   v_i, v_u, v_d
        FROM   enrollment_audit
        WHERE  changed_at >= v_start;
       
        IF v_i = 1 AND v_u = v_g1_rows + v_g7_dropped + 1 AND v_d = 0 THEN
            pass('G17', 'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d);
        ELSE
            fail('G17', 'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d
                        || ' (expected U = ' || (v_g1_rows + v_g7_dropped + 1) || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN fail('G17', SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Audit report of this run:');
    report_pkg.audit_report(v_start);
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');

    
    ROLLBACK;

    -- G18
    SELECT COUNT(*) INTO v_enr_after FROM enrollments;
    SELECT COUNT(*) INTO v_stu_after FROM students;
    SELECT max_students INTO v_max115_after FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_audit_after FROM enrollment_audit WHERE changed_at >= v_start;
    v_mismatch_after := count_mismatches;

    DBMS_OUTPUT.PUT_LINE('After ROLLBACK: ' || v_enr_after || ' enrollments, ' || v_stu_after
                         || ' students, course 115 has ' || v_max115_after
                         || ' seats, ' || v_audit_after || ' audit rows from this run, '
                         || v_mismatch_after || ' grade mismatches');
    IF v_enr_after = v_enr_before AND v_stu_after = v_stu_before
       AND v_max115_after = v_max115_before AND v_audit_after = 0
       AND v_mismatch_after = v_mismatch_before THEN
        pass('G18', 'data is back to its original state');
    ELSE
        fail('G18', 'data is different from the start');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Tests passed: ' || v_pass || ', failed: ' || v_fail);
EXCEPTION
    WHEN OTHERS THEN
        
        ROLLBACK;
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('Go-Live test stopped: ' || SQLERRM);
END;
/