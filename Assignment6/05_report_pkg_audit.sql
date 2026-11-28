-- ============================================================================
-- 06_go_live_test.sql
-- Author : Iranzi Fidele | ID: 29604
-- Phase 5.1: Go-Live Test Suite (G1 - G18) in a Single Transaction
-- ============================================================================
SET SERVEROUTPUT ON

DECLARE
    v_g5_enr_id   NUMBER;
    v_g13_enr_id  NUMBER;
    v_g14_enr_id  NUMBER;
    v_g16_enr_id  NUMBER;
    v_c101_id     NUMBER;
    v_c115_id     NUMBER;
    v_ins_cnt     NUMBER;
    v_upd_cnt     NUMBER;
    v_del_cnt     NUMBER;
BEGIN
    BEGIN
        SELECT course_id INTO v_c101_id
          FROM courses
         WHERE (course_code = 'CS101' OR course_id = 101)
           AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_c101_id := 101;
    END;

    BEGIN
        SELECT course_id INTO v_c115_id
          FROM courses
         WHERE (course_code = 'CS115' OR course_id = 115)
           AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_c115_id := 115;
    END;

    SELECT enrollment_id INTO v_g13_enr_id
      FROM (
          SELECT enrollment_id
            FROM enrollments
           WHERE score IS NOT NULL
           ORDER BY enrollment_id
      )
     WHERE ROWNUM = 1;

    SELECT enrollment_id INTO v_g14_enr_id
      FROM (
          SELECT enrollment_id
            FROM enrollments
           WHERE grade IS NOT NULL
           ORDER BY enrollment_id
      )
     WHERE ROWNUM = 1;

    SELECT enrollment_id INTO v_g16_enr_id
      FROM (
          SELECT enrollment_id
            FROM enrollments
           ORDER BY enrollment_id DESC
      )
     WHERE ROWNUM = 1;

    -- G1
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;
        DBMS_OUTPUT.PUT_LINE('G1 PASS: rows updated = ' || SQL%ROWCOUNT);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;

    -- G2
    BEGIN
        INSERT INTO students (first_name, last_name, email)
        VALUES ('jane', 'DOE', 'Jane.Doe@Email.com');
        DBMS_OUTPUT.PUT_LINE('G2 PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;

    -- G3
    BEGIN
        INSERT INTO students (first_name, last_name, email)
        VALUES ('Jane', 'Doe', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3 FAIL: expected -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G4
    BEGIN
        UPDATE students
           SET status = 'Expelled'
         WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4 FAIL: expected -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G5
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1010, 103)
        RETURNING enrollment_id INTO v_g5_enr_id;
        DBMS_OUTPUT.PUT_LINE('G5 PASS: enrollment_id = ' || v_g5_enr_id);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;

    -- G6
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6 FAIL: expected -20109');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G7
    BEGIN
        UPDATE students
           SET status = 'Suspended'
         WHERE student_id = 1049;
        DBMS_OUTPUT.PUT_LINE('G7 PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;

    -- G8
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8 FAIL: expected -20102');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G9
    BEGIN
        UPDATE courses
           SET max_students = 3
         WHERE course_id = v_c115_id;
        DBMS_OUTPUT.PUT_LINE('G9 PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;

    -- G10
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1020, v_c115_id);
        DBMS_OUTPUT.PUT_LINE('G10 FAIL: expected -20103');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G11
    BEGIN
        UPDATE courses
           SET max_students = 2
         WHERE course_id = v_c115_id;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: expected -20107');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G12
    BEGIN
        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_g5_enr_id;
        DBMS_OUTPUT.PUT_LINE('G12 PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- G13
    BEGIN
        UPDATE enrollments
           SET score = 105
         WHERE enrollment_id = v_g13_enr_id;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: expected -20104');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G14
    BEGIN
        UPDATE enrollments
           SET grade = 'A'
         WHERE enrollment_id = v_g14_enr_id;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: expected -20105');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G15
    BEGIN
        DELETE FROM courses
         WHERE course_id = v_c101_id;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: expected -20106');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G16
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            DELETE FROM enrollments
             WHERE enrollment_id = v_g16_enr_id;
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: expected -20108');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16 PASS');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
                END IF;
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
      INTO v_ins_cnt, v_upd_cnt, v_del_cnt
      FROM enrollment_audit;
    DBMS_OUTPUT.PUT_LINE('G17 Counts -> I=' || v_ins_cnt ||
                         ', U=' || v_upd_cnt || ', D=' || v_del_cnt);

    report_pkg.audit_report(SYSTIMESTAMP - INTERVAL '1' HOUR);
END;
/

-- G18
ROLLBACK;

SELECT
    (SELECT COUNT(*) FROM enrollments) AS enrollments_count,
    (SELECT COUNT(*) FROM students)    AS students_count,
    (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_max_students,
    (SELECT COUNT(*) FROM enrollment_audit) AS audit_rows_count
FROM dual;