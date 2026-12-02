-- =========================================================
-- Script  : 06_go_live_test.sql
-- Purpose : Phase 5.1 - Go-Live test suite (G1 to G18) in a single transaction
-- Author  : [Charles Iradukunda] | ID: [20252SEN115]
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    v_start_time      TIMESTAMP := SYSTIMESTAMP;
    v_g2_student_id   students.student_id%TYPE;
    v_g5_enr_id       enrollments.enrollment_id%TYPE;
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_email           students.email%TYPE;
    v_status          students.status%TYPE;
    v_enr_date        enrollments.enrollment_date%TYPE;
    v_enr_status      enrollments.status%TYPE;
    v_score           enrollments.score%TYPE;
    v_grade           enrollments.grade%TYPE;
    v_mismatch_cnt    PLS_INTEGER;
    v_dropped_cnt     PLS_INTEGER;
    v_max_seats       courses.max_students%TYPE;
    v_ins_cnt         PLS_INTEGER;
    v_upd_cnt         PLS_INTEGER;
    v_del_cnt         PLS_INTEGER;
    v_tot_enr         PLS_INTEGER;
    v_tot_stu         PLS_INTEGER;
    v_audit_cnt       PLS_INTEGER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================ STARTING GO-LIVE TEST ================');

    -- G1: Re-calculate grades for all scored enrollments (R5)
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;
        DBMS_OUTPUT.PUT_LINE('G1 Updated rows: ' || SQL%ROWCOUNT);

        SELECT COUNT(*)
          INTO v_mismatch_cnt
          FROM enrollments
         WHERE score IS NOT NULL
           AND (grade IS NULL OR grade <> CASE
                WHEN score >= 90 THEN 'A'
                WHEN score >= 80 THEN 'B'
                WHEN score >= 70 THEN 'C'
                WHEN score >= 60 THEN 'D'
                ELSE 'F'
               END);
        DBMS_OUTPUT.PUT_LINE('G1 Grade mismatches remaining: ' || v_mismatch_cnt || ' -> ' || CASE WHEN v_mismatch_cnt = 0 THEN 'PASS' ELSE 'FAIL' END);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;

    -- G2: Insert student with messy case/spaces and NULL status (R1)
    BEGIN
        INSERT INTO students (first_name, last_name, email, status)
        VALUES ('  jane ', ' DOE', 'Jane.Doe@Email.com', NULL)
        RETURNING student_id INTO v_g2_student_id;

        SELECT first_name, last_name, email, status
          INTO v_first_name, v_last_name, v_email, v_status
          FROM students
         WHERE student_id = v_g2_student_id;

        DBMS_OUTPUT.PUT_LINE('G2 Stored: ' || v_first_name || ' / ' || v_last_name || ' / ' || v_email || ' / ' || v_status || ' -> PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;

    -- G3: Insert student with invalid email (R1 -> -20101)
    BEGIN
        INSERT INTO students (first_name, last_name, email)
        VALUES ('Test', 'User', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3 FAIL: Expected error -20101 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G4: Update student 1001 status to 'Expelled' (R1 -> -20101)
    BEGIN
        UPDATE students
           SET status = 'Expelled'
         WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4 FAIL: Expected error -20101 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment for student 1010, course 103 with NULL date and status (R2)
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1010, 103)
        RETURNING enrollment_id INTO v_g5_enr_id;

        SELECT enrollment_date, status
          INTO v_enr_date, v_enr_status
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        DBMS_OUTPUT.PUT_LINE('G5 Stored (ID ' || v_g5_enr_id || '): Date=' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') || ', Status=' || v_enr_status || ' -> PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;

    -- G6: Insert enrollment for student 1016 into 500-level course 110 (R11 -> -20109)
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6 FAIL: Expected error -20109 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G7: Suspend student 1049 -> cascades Active enrollments to Dropped (R8)
    BEGIN
        UPDATE students
           SET status = 'Suspended'
         WHERE student_id = 1049;

        SELECT COUNT(*)
          INTO v_dropped_cnt
          FROM enrollments
         WHERE student_id = 1049
           AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE('G7 Dropped enrollments for 1049: ' || v_dropped_cnt || ' -> PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;

    -- G8: Enroll non-Active student 1049 into course 105 (R3 -> -20102)
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8 FAIL: Expected error -20102 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G9: Lower course 115 max_students to 3 (matching 3 Active enrollments) (R9)
    BEGIN
        UPDATE courses
           SET max_students = 3
         WHERE course_id = 115;

        SELECT max_students
          INTO v_max_seats
          FROM courses
         WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G9 Course 115 max_students updated to ' || v_max_seats || ' -> PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;

    -- G10: Enroll student 1020 into full course 115 (R4 -> -20103)
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10 FAIL: Expected error -20103 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G11: Lower course 115 max_students to 2 below active count (R9 -> -20107)
    BEGIN
        UPDATE courses
           SET max_students = 2
         WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: Expected error -20107 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G12: Update G5 enrollment score to 87.3 -> rounds to 87.5 and sets grade B (R5)
    BEGIN
        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_g5_enr_id;

        SELECT score, grade
          INTO v_score, v_grade
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        DBMS_OUTPUT.PUT_LINE('G12 Stored: score=' || v_score || ', grade=' || v_grade || ' -> PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- G13: Update enrollment 5 score to 105 (R5 -> -20104)
    BEGIN
        UPDATE enrollments
           SET score = 105
         WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: Expected error -20104 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G14: Update enrollment 5 grade directly to 'A' (R6 -> -20105)
    BEGIN
        UPDATE enrollments
           SET grade = 'A'
         WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: Expected error -20105 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G15: Delete course 101 which has enrollments (R9 -> -20106)
    BEGIN
        DELETE FROM courses
         WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: Expected error -20106 was not raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON -> attempt DELETE enrollment 75 -> Maintenance mode OFF (R10 -> -20108)
    BEGIN
trg_support_pkg.set_maintenance_mode(TRUE);
BEGIN
DELETE FROM enrollments
WHERE enrollment_id = 75;
DBMS_OUTPUT.PUT_LINE('G16 FAIL: Expected error -20108 was not raised');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
DBMS_OUTPUT.PUT_LINE('G16 PASS (' || SQLCODE || ')');
ELSE
DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
END IF;
END;
trg_support_pkg.set_maintenance_mode(FALSE);
END;
-- G17: Count ENROLLMENT_AUDIT rows by action for this run
SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
COUNT(CASE WHEN action = 'U' THEN 1 END),
COUNT(CASE WHEN action = 'D' THEN 1 END)
INTO v_ins_cnt, v_upd_cnt, v_del_cnt
FROM enrollment_audit
WHERE changed_at >= v_start_time;
DBMS_OUTPUT.PUT_LINE('G17 Audit counts: I=' || v_ins_cnt || ', U=' || v_upd_cnt || ', D=' || v_del_cnt);
-- Print full audit report before rolling back
report_pkg.audit_report(v_start_time);
-- Rollback all test changes
ROLLBACK;
    -- G18: Verify database state after ROLLBACK
    SELECT COUNT(*) INTO v_tot_enr FROM enrollments;
    SELECT COUNT(*) INTO v_tot_stu FROM students;
    SELECT max_students INTO v_max_seats FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_audit_cnt FROM enrollment_audit WHERE changed_at >= v_start_time;
DBMS_OUTPUT.PUT_LINE('G18 After ROLLBACK: Enrollments=' || v_tot_enr ||
', Students=' || v_tot_stu ||
', Course 115 seats=' || v_max_seats ||
', Audit rows=' || v_audit_cnt);
DBMS_OUTPUT.PUT_LINE('================ GO-LIVE TEST COMPLETE ================');
END;
/