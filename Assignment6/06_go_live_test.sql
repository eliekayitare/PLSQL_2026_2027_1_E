-- ===========================================
-- File    : 06_go_live_test.sql
-- Purpose : Prove database triggers enforce rules
--           when users execute direct SQL.
-- Rules   : R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11
-- Author  : [SHEMA CEDRIC] | ID: [29545]
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_g5_enr_id   enrollments.enrollment_id%TYPE;
    v_g5_score    enrollments.score%TYPE;
    v_g5_grade    enrollments.grade%TYPE;
    v_g5_date     enrollments.enrollment_date%TYPE;
    v_g5_status   enrollments.status%TYPE;

    v_s_fname     students.first_name%TYPE;
    v_s_lname     students.last_name%TYPE;
    v_s_email     students.email%TYPE;
    v_s_status    students.status%TYPE;

    v_s1049_stat  students.status%TYPE;
    v_s1049_drops NUMBER;
    v_c115_max    courses.max_students%TYPE;
    v_e5_score    enrollments.score%TYPE;
    v_e5_grade    enrollments.grade%TYPE;
    v_cnt_i       NUMBER := 0;
    v_cnt_u       NUMBER := 0;
    v_cnt_d       NUMBER := 0;

    PROCEDURE run_test(
        p_code   IN VARCHAR2,
        p_passed IN BOOLEAN,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
    BEGIN
        IF p_passed THEN
            DBMS_OUTPUT.PUT_LINE(p_code || ' : PASS' ||
                CASE WHEN p_detail IS NOT NULL THEN ' (' || p_detail || ')' ELSE '' END);
        ELSE
            DBMS_OUTPUT.PUT_LINE(p_code || ' : FAIL' ||
                CASE WHEN p_detail IS NOT NULL THEN ' - ' || p_detail ELSE '' END);
        END IF;
    END run_test;
BEGIN
 
  -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        run_test('G1', SQL%ROWCOUNT = 66, 'rows updated=' || SQL%ROWCOUNT);
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G1', FALSE, SQLERRM);
    END;

    -- G2: INSERT student jane / DOE / Jane.Doe@Email.com, no status
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (
            (SELECT NVL(MAX(student_id), 0) + 1 FROM students),
            'jane',
            'DOE',
            'Jane.Doe@Email.com'
        );

        SELECT first_name, last_name, email, status
        INTO v_s_fname, v_s_lname, v_s_email, v_s_status
        FROM students
        WHERE email = 'jane.doe@email.com';

        run_test(
            'G2',
            v_s_fname = 'Jane' AND v_s_lname = 'Doe' AND
            v_s_email = 'jane.doe@email.com' AND v_s_status = 'Active',
            v_s_fname || '/' || v_s_lname || '/' || v_s_email || '/' || v_s_status
        );
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G2', FALSE, SQLERRM);
    END;

    -- G3: INSERT student with invalid email 'jane.doe-at-email' -> -20101
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (
            (SELECT NVL(MAX(student_id), 0) + 1 FROM students),
            'Bad',
            'Email',
            'jane.doe-at-email',
            'Active'
        );
        run_test('G3', FALSE, 'Expected -20101 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G3', SQLCODE = trg_support_pkg.c_err_invalid_student, SQLERRM);
    END;

    -- G4: UPDATE student 1001 SET status = 'Expelled' -> -20101
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;
        run_test('G4', FALSE, 'Expected -20101 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G4', SQLCODE = trg_support_pkg.c_err_invalid_student, SQLERRM);
    END;

    -- G5: INSERT enrollment student 1010, course 103, no date or status
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1010,
            103
        );

        SELECT enrollment_id, enrollment_date, status
        INTO v_g5_enr_id, v_g5_date, v_g5_status
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
        ORDER BY enrollment_id DESC
        FETCH FIRST 1 ROW ONLY;

        run_test(
            'G5',
            TRUNC(v_g5_date) = TRUNC(SYSDATE) AND v_g5_status = 'Active',
            'id=' || v_g5_enr_id || ', date=' || TO_CHAR(v_g5_date, 'YYYY-MM-DD') ||
            ', status=' || v_g5_status
        );
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G5', FALSE, SQLERRM);
    END;

    -- G6: INSERT enrollment student 1016, course 110 -> -20109 (GPA too low)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1016,
            110
        );
        run_test('G6', FALSE, 'Expected -20109 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G6', SQLCODE = trg_support_pkg.c_err_gpa_too_low, SQLERRM);
    END;

    -- G7: UPDATE student 1049 SET status = 'Suspended' -> 1 enrollment set to Dropped
    BEGIN
        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT status INTO v_s1049_stat FROM students WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_s1049_drops
        FROM enrollment_audit
        WHERE student_id = 1049
          AND action = 'U'
          AND old_status = 'Active'
          AND new_status = 'Dropped';

        run_test(
            'G7',
            v_s1049_stat = 'Suspended' AND v_s1049_drops = 1,
            'status=' || v_s1049_stat || ', dropped=' || v_s1049_drops
        );
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G7', FALSE, SQLERRM);
    END;

    -- G8: INSERT enrollment student 1049, course 105 -> -20102 (student not active)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1049,
            105
        );
        run_test('G8', FALSE, 'Expected -20102 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G8', SQLCODE = trg_support_pkg.c_err_student_not_active, SQLERRM);
    END;

    -- G9: UPDATE course 115 SET max_students = 3 -> Allowed
    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        SELECT max_students INTO v_c115_max FROM courses WHERE course_id = 115;
        run_test('G9', v_c115_max = 3, 'max_students=' || v_c115_max);
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G9', FALSE, SQLERRM);
    END;

    -- G10: INSERT enrollment student 1020, course 115 -> -20103 (course full)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1020,
            115
        );
        run_test('G10', FALSE, 'Expected -20103 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G10', SQLCODE = trg_support_pkg.c_err_course_full, SQLERRM);
    END;

    -- G11: UPDATE course 115 SET max_students = 2 -> -20107 (capacity too low)
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;
        run_test('G11', FALSE, 'Expected -20107 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G11', SQLCODE = trg_support_pkg.c_err_capacity_too_low, SQLERRM);
    END;

    -- G12: UPDATE the G5 enrollment SET score = 87.3 -> 87.5, grade B
    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enr_id;

        SELECT score, grade
        INTO v_g5_score, v_g5_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enr_id;

        run_test(
            'G12',
            v_g5_score = 87.5 AND v_g5_grade = 'B',
            'score=' || v_g5_score || ', grade=' || v_g5_grade
        );
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G12', FALSE, SQLERRM);
    END;

    -- G13: UPDATE enrollment 5 SET score = 105 -> -20104 (invalid score)
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;
        run_test('G13', FALSE, 'Expected -20104 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G13', SQLCODE = trg_support_pkg.c_err_invalid_score, SQLERRM);
    END;

    -- G14: UPDATE enrollment 5 SET grade = 'A' -> -20105 (grade change)
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;
        run_test('G14', FALSE, 'Expected -20105 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G14', SQLCODE = trg_support_pkg.c_err_grade_change, SQLERRM);
    END;

    -- G15: DELETE course 101 -> -20106 (course in use)
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;
        run_test('G15', FALSE, 'Expected -20106 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            run_test('G15', SQLCODE = trg_support_pkg.c_err_course_in_use, SQLERRM);
    END;

    -- G16: Maintenance mode ON -> DELETE enrollment 75 (-20108) -> Maintenance mode OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            DELETE FROM enrollments WHERE enrollment_id = 75;
            run_test('G16', FALSE, 'Expected -20108 but succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                run_test('G16', SQLCODE = trg_support_pkg.c_err_maintenance_mode, SQLERRM);
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

  -- G17: Count ENROLLMENT_AUDIT rows by action for this run
    SELECT
        NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO v_cnt_i, v_cnt_u, v_cnt_d
    FROM enrollment_audit;

    run_test(
        'G17',
        v_cnt_i = 1 AND v_cnt_u = 68 AND v_cnt_d = 0,
        'I=' || v_cnt_i || ', U=' || v_cnt_u || ', D=' || v_cnt_d
    );

    -- Call audit_report before ROLLBACK
    report_pkg.audit_report(TRUNC(SYSTIMESTAMP));
END;
/

-- G18: ROLLBACK and verify original state
ROLLBACK;

SELECT
    (SELECT COUNT(*) FROM enrollments)     AS enrollment_count,
    (SELECT COUNT(*) FROM students)        AS student_count,
    (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
    (SELECT COUNT(*) FROM enrollment_audit) AS audit_row_count
FROM dual;
-- ============================================================
-- END OF PHASE 5
-- ============================================================