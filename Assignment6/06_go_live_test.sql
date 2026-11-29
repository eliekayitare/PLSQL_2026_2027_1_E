-- ============================================================================
-- File: 06_go_live_test.sql
-- Phase 5.1: Go-Live Test Using Plain SQL (INSY 8311 - Assignment 6)
-- Author: ONDO ABESSOLO Diamant Anthony | ID: 26237
-- ============================================================================

SET SERVEROUTPUT ON;

DECLARE
    v_pass_cnt          PLS_INTEGER := 0;
    v_fail_cnt          PLS_INTEGER := 0;
    v_next_stu_id       NUMBER;
    v_next_enr_id       NUMBER;
    v_g5_enr_id         NUMBER;
    v_test_enr_id       NUMBER;
    v_grade_test_enr_id NUMBER;
    v_g12_score         NUMBER;
    v_g12_grade         VARCHAR2(2);
    v_g5_date           DATE;
    v_g5_status         VARCHAR2(20);
    v_stu_name          VARCHAR2(120);
    v_stu_email         VARCHAR2(150);
    v_stu_status        VARCHAR2(20);
    v_cnt_i             NUMBER := 0;
    v_cnt_u             NUMBER := 0;
    v_cnt_d             NUMBER := 0;
    v_enr_cnt           NUMBER := 0;

    PROCEDURE record_result(p_test IN VARCHAR2, p_ok IN BOOLEAN, p_note IN VARCHAR2) IS
    BEGIN
        IF p_ok THEN
            v_pass_cnt := v_pass_cnt + 1;
            DBMS_OUTPUT.PUT_LINE(p_test || ' [PASS]: ' || p_note);
        ELSE
            v_fail_cnt := v_fail_cnt + 1;
            DBMS_OUTPUT.PUT_LINE(p_test || ' [FAIL]: ' || p_note);
        END IF;
    END record_result;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Starting Go-Live Test Suite (G1 - G18) ===');

    SELECT MIN(enrollment_id)
      INTO v_test_enr_id
      FROM enrollments
     WHERE score IS NOT NULL;

    SELECT MIN(enrollment_id)
      INTO v_grade_test_enr_id
      FROM enrollments
     WHERE NVL(grade, '~') <> 'A';

    -- G1: re-score graded enrollments via plain SQL so stored grades match R5
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;

        record_result('G1', SQL%ROWCOUNT = 66, 'Updated ' || SQL%ROWCOUNT || ' graded enrollment row(s)');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G1', FALSE, SQLERRM);
    END;

    -- G2: insert student with mixed-case name/email and no status
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
          INTO v_next_stu_id
          FROM students;

        INSERT INTO students (student_id, first_name, last_name, email, gpa)
        VALUES (v_next_stu_id, 'jane', 'DOE', 'Jane.Doe@Email.com', 3.50);

        SELECT first_name || ' / ' || last_name, email, status
          INTO v_stu_name, v_stu_email, v_stu_status
          FROM students
         WHERE student_id = v_next_stu_id;

        record_result(
            'G2',
            v_stu_name = 'Jane / Doe' AND v_stu_email = 'jane.doe@email.com' AND v_stu_status = 'Active',
            'Stored as ' || v_stu_name || ' / ' || v_stu_email || ' / ' || v_stu_status
        );
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G2', FALSE, SQLERRM);
    END;

    -- G3: insert student with invalid email (expect -20101)
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
          INTO v_next_stu_id
          FROM students;

        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (v_next_stu_id, 'Bad', 'Email', 'jane.doe-at-email', 'Active');

        record_result('G3', FALSE, 'Expected -20101 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G3', SQLCODE = trg_support_pkg.c_err_invalid_student, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G4: update student 1001 status to invalid value 'Expelled' (expect -20101)
    BEGIN
        UPDATE students
           SET status = 'Expelled'
         WHERE student_id = 1001;

        record_result('G4', FALSE, 'Expected -20101 but update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G4', SQLCODE = trg_support_pkg.c_err_invalid_student, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G5: insert enrollment for student 1010, course 103, no date or status
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_next_enr_id
          FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next_enr_id, 1010, 103);

        v_g5_enr_id := v_next_enr_id;

        SELECT TRUNC(enrollment_date), status
          INTO v_g5_date, v_g5_status
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        record_result(
            'G5',
            v_g5_date = TRUNC(SYSDATE) AND v_g5_status = 'Active',
            'Enrollment ID ' || v_g5_enr_id || ' date=' || TO_CHAR(v_g5_date, 'YYYY-MM-DD') || ', status=' || v_g5_status
        );
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G5', FALSE, SQLERRM);
    END;

    -- G6: insert enrollment for student 1016 in 500-level course 110 (expect -20109)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_next_enr_id
          FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next_enr_id, 1016, 110);

        record_result('G6', FALSE, 'Expected -20109 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G6', SQLCODE = trg_support_pkg.c_err_gpa_too_low, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G7: update student 1049 status to 'Suspended' (expect 1 active enrollment set to Dropped)
    BEGIN
        UPDATE students
           SET status = 'Suspended'
         WHERE student_id = 1049;

        SELECT COUNT(*)
          INTO v_enr_cnt
          FROM enrollments
         WHERE student_id = 1049
           AND status = 'Dropped';

        record_result('G7', v_enr_cnt = 1, 'Dropped enrollments for student 1049: ' || v_enr_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G7', FALSE, SQLERRM);
    END;

    -- G8: insert enrollment for non-active student 1049 in course 105 (expect -20102)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_next_enr_id
          FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next_enr_id, 1049, 105);

        record_result('G8', FALSE, 'Expected -20102 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G8', SQLCODE = trg_support_pkg.c_err_student_not_active, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G9: update course 115 max_students to 3 (allowed when active count <= 3)
    BEGIN
        UPDATE courses
           SET max_students = 3
         WHERE course_id = 115;

        SELECT COUNT(*)
          INTO v_enr_cnt
          FROM enrollments
         WHERE course_id = 115
           AND status = 'Active';

        record_result('G9', v_enr_cnt <= 3, 'Course 115 max_students=3 allowed; active enrollments=' || v_enr_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G9', FALSE, SQLERRM);
    END;

    -- G10: insert enrollment for student 1020 in course 115 (expect -20103)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_next_enr_id
          FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next_enr_id, 1020, 115);

        record_result('G10', FALSE, 'Expected -20103 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G10', SQLCODE = trg_support_pkg.c_err_course_full, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G11: update course 115 max_students to 2 (expect -20107)
    BEGIN
        UPDATE courses
           SET max_students = 2
         WHERE course_id = 115;

        record_result('G11', FALSE, 'Expected -20107 but update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G11', SQLCODE = trg_support_pkg.c_err_capacity_too_low, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G12: update the G5 enrollment score to 87.3 (expect 87.5 and grade B)
    BEGIN
        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_g5_enr_id;

        SELECT score, grade
          INTO v_g12_score, v_g12_grade
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        record_result(
            'G12',
            v_g12_score = 87.5 AND v_g12_grade = 'B',
            'Enrollment ' || v_g5_enr_id || ' score=' || v_g12_score || ', grade=' || v_g12_grade
        );
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G12', FALSE, SQLERRM);
    END;

    -- G13: update an existing enrollment score to 105 (expect -20104)
    BEGIN
        UPDATE enrollments
           SET score = 105
         WHERE enrollment_id = v_test_enr_id;

        IF SQL%ROWCOUNT = 0 THEN
            record_result('G13', FALSE, 'No enrollment row found for ID ' || NVL(TO_CHAR(v_test_enr_id), 'NULL'));
        ELSE
            record_result('G13', FALSE, 'Expected -20104 but update succeeded on enrollment ' || v_test_enr_id);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G13', SQLCODE = trg_support_pkg.c_err_invalid_score, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G14: update an existing enrollment grade directly to 'A' (expect -20105)
    BEGIN
        UPDATE enrollments
           SET grade = 'A'
         WHERE enrollment_id = v_grade_test_enr_id;

        IF SQL%ROWCOUNT = 0 THEN
            record_result('G14', FALSE, 'No enrollment row found for ID ' || NVL(TO_CHAR(v_grade_test_enr_id), 'NULL'));
        ELSE
            record_result('G14', FALSE, 'Expected -20105 but update succeeded on enrollment ' || v_grade_test_enr_id);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G14', SQLCODE = trg_support_pkg.c_err_grade_change, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G15: delete course 101 (expect -20106)
    BEGIN
        DELETE FROM courses
         WHERE course_id = 101;

        record_result('G15', FALSE, 'Expected -20106 but delete succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            record_result('G15', SQLCODE = trg_support_pkg.c_err_course_in_use, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    -- G16: maintenance mode ON, DELETE enrollment 75 (expect -20108), then maintenance mode OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            DELETE FROM enrollments
             WHERE enrollment_id = 75;

            record_result('G16', FALSE, 'Expected -20108 while maintenance mode ON');
        EXCEPTION
            WHEN OTHERS THEN
                record_result('G16', SQLCODE = trg_support_pkg.c_err_maintenance_mode, 'SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            record_result('G16', FALSE, SQLERRM);
    END;

    -- G17: count ENROLLMENT_AUDIT rows by action for this run
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
      INTO v_cnt_i, v_cnt_u, v_cnt_d
      FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17 Audit Counts -> I=' || v_cnt_i || ', U=' || v_cnt_u || ', D=' || v_cnt_d);

    DBMS_OUTPUT.PUT_LINE('--- Audit Report Before Rollback ---');
    report_pkg.audit_report;

    DBMS_OUTPUT.PUT_LINE('Passed: ' || v_pass_cnt || ', Failed: ' || v_fail_cnt);
END;
/

ROLLBACK;

-- G18: verify state after ROLLBACK
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS students_after_rollback    FROM students;
SELECT max_students AS course_115_seats_after_rollback FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS audit_rows_after_rollback  FROM enrollment_audit;

-- re-check grade mismatch baseline after G1/G18 rollback
SELECT
    e.enrollment_id,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS expected_grade
FROM
    enrollments e
WHERE
    e.score IS NOT NULL
    AND NVL(e.grade, '~') <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END;