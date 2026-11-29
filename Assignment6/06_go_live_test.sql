-- ============================================================================
-- File:   06_go_live_test.sql
-- Phase:  Phase 5.1 - Go-Live Test Suite (G1 - G18)
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Dukuze Hubert Tobi  ID: 29673
-- ============================================================================

SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;

-- Ensure clean transaction start
ROLLBACK;

DECLARE
    v_start_time       TIMESTAMP := SYSTIMESTAMP;
    v_new_student_id   students.student_id%TYPE;
    v_g5_enrollment_id enrollments.enrollment_id%TYPE;
    v_count            PLS_INTEGER;
    v_str1             VARCHAR2(100);
    v_str2             VARCHAR2(100);
    v_str3             VARCHAR2(100);
    v_str4             VARCHAR2(100);
    v_num1             NUMBER;
    v_date1            DATE;
    v_ins_cnt          PLS_INTEGER;
    v_upd_cnt          PLS_INTEGER;
    v_del_cnt          PLS_INTEGER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('STARTING GO-LIVE TEST SUITE (G1 - G18)');
    DBMS_OUTPUT.PUT_LINE('====================================================================');

    -- ------------------------------------------------------------------------
    -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    -- Expected: 71 rows updated; grade-mismatch query returns 0 rows
    -- ------------------------------------------------------------------------
    UPDATE enrollments
       SET score = score
     WHERE score IS NOT NULL;
    v_count := SQL%ROWCOUNT;

    SELECT COUNT(*)
      INTO v_ins_cnt
      FROM enrollments
     WHERE score IS NOT NULL
       AND (grade IS NULL OR grade <> reg_util_pkg.letter_grade(score));

    DBMS_OUTPUT.PUT_LINE('G1: Rows updated = ' || v_count ||
                         ', Remaining grade mismatches = ' || v_ins_cnt ||
                         CASE WHEN v_ins_cnt = 0 THEN ' -> PASS' ELSE ' -> FAIL' END);

    -- ------------------------------------------------------------------------
    -- G2: INSERT student ('jane', 'DOE', 'Jane.Doe@Email.com', NULL status)
    -- Expected: Stored as Jane / Doe / jane.doe@email.com / Active
    -- ------------------------------------------------------------------------
    SELECT NVL(MAX(student_id), 1000) + 1 INTO v_new_student_id FROM students;

    INSERT INTO students (student_id, first_name, last_name, email, status, gpa)
    VALUES (v_new_student_id, 'jane', 'DOE', 'Jane.Doe@Email.com', NULL, 3.5);

    SELECT first_name, last_name, email, status
      INTO v_str1, v_str2, v_str3, v_str4
      FROM students
     WHERE student_id = v_new_student_id;

    DBMS_OUTPUT.PUT_LINE('G2: Stored as ' || v_str1 || ' / ' || v_str2 || ' / ' ||
                         v_str3 || ' / ' || v_str4 ||
                         CASE WHEN v_str1 = 'Jane' AND v_str2 = 'Doe'
                               AND v_str3 = 'jane.doe@email.com' AND v_str4 = 'Active'
                              THEN ' -> PASS' ELSE ' -> FAIL' END);

    -- ------------------------------------------------------------------------
    -- G3: INSERT student with invalid e-mail 'jane.doe-at-email'
    -- Expected: -20101 (invalid student)
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (v_new_student_id + 1, 'Test', 'User', 'jane.doe-at-email', 'Active');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G4: UPDATE student 1001 SET status = 'Expelled'
    -- Expected: -20101 (invalid student)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL (Update succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G5: INSERT enrollment: student 1010, course 103, no date or status
    -- Expected: Inserted with today's date and status Active
    -- ------------------------------------------------------------------------
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enrollment_id FROM enrollments;

    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_g5_enrollment_id, 1010, 103);

    SELECT enrollment_date, status
      INTO v_date1, v_str1
      FROM enrollments
     WHERE enrollment_id = v_g5_enrollment_id;

    DBMS_OUTPUT.PUT_LINE('G5: Date = ' || TO_CHAR(v_date1, 'YYYY-MM-DD') ||
                         ', Status = ' || v_str1 ||
                         CASE WHEN TRUNC(v_date1) = TRUNC(SYSDATE) AND v_str1 = 'Active'
                              THEN ' -> PASS' ELSE ' -> FAIL' END);

    -- ------------------------------------------------------------------------
    -- G6: INSERT enrollment: student 1016, course 110 (500-level, low GPA)
    -- Expected: -20109 (GPA too low)
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enrollment_id + 1, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G7: UPDATE student 1049 SET status = 'Suspended'
    -- Expected: 1 enrollment set to Dropped (via R8 cascade)
    -- ------------------------------------------------------------------------
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

    SELECT COUNT(*)
      INTO v_count
      FROM enrollments
     WHERE student_id = 1049
       AND status = 'Dropped';

    DBMS_OUTPUT.PUT_LINE('G7: Dropped enrollments for student 1049 = ' || v_count ||
                         CASE WHEN v_count >= 1 THEN ' -> PASS' ELSE ' -> FAIL' END);

    -- ------------------------------------------------------------------------
    -- G8: INSERT enrollment: student 1049, course 105
    -- Expected: -20102 (student not active)
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enrollment_id + 2, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G9: UPDATE course 115 SET max_students = 3
    -- Expected: Allowed (3 Active enrollments)
    -- ------------------------------------------------------------------------
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    SELECT max_students INTO v_count FROM courses WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G9: Course 115 max_students = ' || v_count ||
                         CASE WHEN v_count = 3 THEN ' -> PASS' ELSE ' -> FAIL' END);

    -- ------------------------------------------------------------------------
    -- G10: INSERT enrollment: student 1020, course 115
    -- Expected: -20103 (course full); insert undone
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enrollment_id + 3, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G11: UPDATE course 115 SET max_students = 2
    -- Expected: -20107 (capacity too low)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11: FAIL (Update succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G12: UPDATE the G5 enrollment SET score = 87.3
    -- Expected: Stored as 87.5, grade B
    -- ------------------------------------------------------------------------
    UPDATE enrollments
       SET score = 87.3
     WHERE enrollment_id = v_g5_enrollment_id;

    SELECT score, grade
      INTO v_num1, v_str1
      FROM enrollments
     WHERE enrollment_id = v_g5_enrollment_id;

    DBMS_OUTPUT.PUT_LINE('G12: Stored score = ' || v_num1 || ', grade = ' || v_str1 ||
                         CASE WHEN v_num1 = 87.5 AND v_str1 = 'B'
                              THEN ' -> PASS' ELSE ' -> FAIL' END);

    -- ------------------------------------------------------------------------
    -- G13: UPDATE enrollment 5 SET score = 105
    -- Expected: -20104 (invalid score)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13: FAIL (Update succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G14: UPDATE enrollment 5 SET grade = 'A'
    -- Expected: -20105 (grade change)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE