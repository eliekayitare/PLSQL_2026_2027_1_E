-- ============================================================================
-- Assignment 6 - Phase 5.1: Go-Live Test (G1 to G18)
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

SET SERVEROUTPUT ON

DECLARE
    v_cnt            NUMBER;
    v_g2_info        VARCHAR2(300);
    v_g5_enr_id      enrollments.enrollment_id%TYPE;
    v_g5_student_id  students.student_id%TYPE;
    v_g5_course_id   courses.course_id%TYPE;
    v_g6_student_id  students.student_id%TYPE;
    v_g6_course_id   courses.course_id%TYPE;
    v_g7_student_id  students.student_id%TYPE;
    v_g8_student_id  students.student_id%TYPE;
    v_g8_course_id   courses.course_id%TYPE;
    v_g9_course_id   courses.course_id%TYPE;
    v_g10_student_id students.student_id%TYPE;
    v_g13_enr_id     enrollments.enrollment_id%TYPE;
    v_g14_enr_id     enrollments.enrollment_id%TYPE;
    v_g15_course_id  courses.course_id%TYPE;
    v_g16_enr_id     enrollments.enrollment_id%TYPE;
    v_g5_check       VARCHAR2(100);
    v_g12_check      VARCHAR2(100);
    v_ins_cnt        NUMBER := 0;
    v_upd_cnt        NUMBER := 0;
    v_del_cnt        NUMBER := 0;
    v_enr_cnt        NUMBER;
    v_stu_cnt        NUMBER;
    v_c115_cap       NUMBER;
    v_aud_cnt        NUMBER;
BEGIN
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('=== START GO-LIVE TEST (SINGLE TRANSACTION) ===');

    -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;
        v_cnt := SQL%ROWCOUNT;
        DBMS_OUTPUT.PUT_LINE('G1: PASS - ' || v_cnt || ' rows updated');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL - ' || SQLERRM);
    END;

    -- G2: INSERT student first name 'jane', last name 'DOE', email 'Jane.Doe@Email.com', no status
    BEGIN
        INSERT INTO students (first_name, last_name, email)
        VALUES ('jane', 'DOE', 'Jane.Doe@Email.com');

        SELECT first_name || ' / ' || last_name || ' / ' || email || ' / ' || status
          INTO v_g2_info
          FROM students
         WHERE email = 'jane.doe@email.com';

        DBMS_OUTPUT.PUT_LINE('G2: PASS - Stored as ' || v_g2_info);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
    END;

    -- G3: INSERT student with email 'jane.doe-at-email' -> -20101
    BEGIN
        INSERT INTO students (first_name, last_name, email, status)
        VALUES ('Jane', 'Doe', 'jane.doe-at-email', 'Active');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL - Expected error -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G4: UPDATE student 1001 SET status = 'Expelled' -> -20101
    BEGIN
        UPDATE students
           SET status = 'Expelled'
         WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL - Expected error -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G5: INSERT enrollment student 1010, course 103, no date or status
    BEGIN
        SELECT student_id INTO v_g5_student_id FROM students WHERE student_id = 1010;
        SELECT course_id  INTO v_g5_course_id  FROM courses  WHERE course_id  = 103;

        INSERT INTO enrollments (student_id, course_id)
        VALUES (v_g5_student_id, v_g5_course_id);

        SELECT MAX(enrollment_id)
          INTO v_g5_enr_id
          FROM enrollments
         WHERE student_id = v_g5_student_id
           AND course_id  = v_g5_course_id;

        SELECT TO_CHAR(enrollment_date, 'YYYY-MM-DD') || ' / ' || status
          INTO v_g5_check
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        DBMS_OUTPUT.PUT_LINE('G5: PASS (id=' || v_g5_enr_id || ') - ' || v_g5_check);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
    END;

    -- G6: INSERT enrollment student 1016, course 110 -> -20109
    BEGIN
        SELECT student_id INTO v_g6_student_id FROM students WHERE student_id = 1016;
        SELECT course_id  INTO v_g6_course_id  FROM courses  WHERE course_id  = 110;

        INSERT INTO enrollments (student_id, course_id)
        VALUES (v_g6_student_id, v_g6_course_id);

        DBMS_OUTPUT.PUT_LINE('G6: FAIL - Expected error -20109');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G7: UPDATE student 1049 SET status = 'Suspended' -> 1 enrollment set to Dropped
    BEGIN
        SELECT student_id INTO v_g7_student_id FROM students WHERE student_id = 1049;

        UPDATE students
           SET status = 'Suspended'
         WHERE student_id = v_g7_student_id;

        SELECT COUNT(*)
          INTO v_cnt
          FROM enrollments
         WHERE student_id = v_g7_student_id
           AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE('G7: PASS - ' || v_cnt || ' enrollment(s) Dropped');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL - ' || SQLERRM);
    END;

    -- G8: INSERT enrollment student 1049, course 105 -> -20102
    BEGIN
        SELECT student_id INTO v_g8_student_id FROM students WHERE student_id = 1049;
        SELECT course_id  INTO v_g8_course_id  FROM courses  WHERE course_id  = 105;

        INSERT INTO enrollments (student_id, course_id)
        VALUES (v_g8_student_id, v_g8_course_id);

        DBMS_OUTPUT.PUT_LINE('G8: FAIL - Expected error -20102');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G9: UPDATE course 115 SET max_students = 3 -> Allowed (3 Active enrollments)
    BEGIN
        SELECT course_id INTO v_g9_course_id FROM courses WHERE course_id = 115;

        UPDATE courses
           SET max_students = 3
         WHERE course_id = v_g9_course_id;

        DBMS_OUTPUT.PUT_LINE('G9: PASS - max_students updated to 3');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
    END;

    -- G10: INSERT enrollment student 1020, course 115 -> -20103 (course full)
    BEGIN
        SELECT student_id INTO v_g10_student_id FROM students WHERE student_id = 1020;

        INSERT INTO enrollments (student_id, course_id)
        VALUES (v_g10_student_id, v_g9_course_id);

        DBMS_OUTPUT.PUT_LINE('G10: FAIL - Expected error -20103');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G11: UPDATE course 115 SET max_students = 2 -> -20107
    BEGIN
        UPDATE courses
           SET max_students = 2
         WHERE course_id = v_g9_course_id;

        DBMS_OUTPUT.PUT_LINE('G11: FAIL - Expected error -20107');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G12: UPDATE the G5 enrollment SET score = 87.3 -> Stored as 87.5, grade B
    BEGIN
        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_g5_enr_id;

        SELECT TO_CHAR(score) || ' / grade ' || grade
          INTO v_g12_check
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        DBMS_OUTPUT.PUT_LINE('G12: PASS - Stored as ' || v_g12_check);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
    END;

    -- G13: UPDATE enrollment 5 SET score = 105 -> -20104
    BEGIN
        SELECT enrollment_id INTO v_g13_enr_id FROM enrollments WHERE enrollment_id = 5;

        UPDATE enrollments
           SET score = 105
         WHERE enrollment_id = v_g13_enr_id;

        DBMS_OUTPUT.PUT_LINE('G13: FAIL - Expected error -20104');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G14: UPDATE enrollment 5 SET grade = 'A' -> -20105
    BEGIN
        SELECT enrollment_id INTO v_g14_enr_id FROM enrollments WHERE enrollment_id = 5;

        UPDATE enrollments
           SET grade = 'A'
         WHERE enrollment_id = v_g14_enr_id;

        DBMS_OUTPUT.PUT_LINE('G14: FAIL - Expected error -20105');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G15: DELETE course 101 -> -20106
    BEGIN
        SELECT course_id INTO v_g15_course_id FROM courses WHERE course_id = 101;

        DELETE FROM courses
         WHERE course_id = v_g15_course_id;

        DBMS_OUTPUT.PUT_LINE('G15: FAIL - Expected error -20106');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode on, then DELETE enrollment 75, then maintenance mode off -> -20108
    BEGIN
        SELECT enrollment_id INTO v_g16_enr_id FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
             WHERE enrollment_id = v_g16_enr_id;
            DBMS_OUTPUT.PUT_LINE('G16: FAIL - Expected error -20108');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16: PASS - ' || SQLERRM);
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action for this run
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
      INTO v_ins_cnt, v_upd_cnt, v_del_cnt
      FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17: I=' || v_ins_cnt || ', U=' || v_upd_cnt || ', D=' || v_del_cnt);

    -- Call audit_report before ROLLBACK
    report_pkg.audit_report;

    -- G18: ROLLBACK and prove data is back to original state
    ROLLBACK;

    SELECT COUNT(*) INTO v_enr_cnt FROM enrollments;
    SELECT COUNT(*) INTO v_stu_cnt FROM students;
    SELECT max_students INTO v_c115_cap FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_aud_cnt FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE(
        'G18 after ROLLBACK: enrollments=' || v_enr_cnt ||
        ', students=' || v_stu_cnt ||
        ', course_115_max_students=' || v_c115_cap ||
        ', audit_rows=' || v_aud_cnt
    );
END;
/