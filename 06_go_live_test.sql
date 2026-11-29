-- Task to do  : 06_go_live_test.sql
SET SERVEROUTPUT ON

DECLARE
    v_rows_cnt     NUMBER;
    v_student_id   students.student_id%TYPE;
    v_course_id    courses.course_id%TYPE;
    v_enr_id       enrollments.enrollment_id%TYPE;
    v_first_name   students.first_name%TYPE;
    v_last_name    students.last_name%TYPE;
    v_email        students.email%TYPE;
    v_status       students.status%TYPE;
    v_enr_date     enrollments.enrollment_date%TYPE;
    v_enr_status   enrollments.status%TYPE;
    v_score        enrollments.score%TYPE;
    v_grade        enrollments.grade%TYPE;
    v_max_stud     courses.max_students%TYPE;
    v_ins_cnt      NUMBER := 0;
    v_upd_cnt      NUMBER := 0;
    v_del_cnt      NUMBER := 0;
    v_stud_cnt     NUMBER;
    v_enr_cnt      NUMBER;
    v_aud_cnt      NUMBER;
BEGIN
    -- G1: Re-score existing graded enrollments to align grades with R5
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;
        v_rows_cnt := SQL%ROWCOUNT;

        SELECT COUNT(*)
          INTO v_rows_cnt
          FROM enrollments e
         WHERE e.score IS NOT NULL
           AND NVL(e.grade, '##') <> CASE
                 WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
                 WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
                 WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
                 WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
                 ELSE 'F'
             END;

        IF SQL%ROWCOUNT >= 0 AND v_rows_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1: PASS (0 mismatches remaining)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1: FAIL (mismatches left: ' || v_rows_cnt || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL - ' || SQLERRM);
    END;

    -- G2: Insert student with messy casing and no status
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_student_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_student_id, '  jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
          INTO v_first_name, v_last_name, v_email, v_status
          FROM students
         WHERE student_id = v_student_id;

        IF v_first_name = 'Jane' AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com' AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2: FAIL (' || v_first_name || '/' || v_last_name || '/' || v_email || '/' || v_status || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
    END;

    -- G3: Invalid email -> -20101
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_student_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (v_student_id, 'Jane', 'Doe', 'jane.doe-at-email', 'Active');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL (expected -20101)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G4: Update student 1001 status to invalid 'Expelled' -> -20101
    BEGIN
        UPDATE students
           SET status = 'Expelled'
         WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL (expected -20101)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment for student 1010, course 103, no date or status
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '103' OR course_id = 103;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1010, v_course_id);

        SELECT enrollment_date, status
          INTO v_enr_date, v_enr_status
          FROM enrollments
         WHERE enrollment_id = v_enr_id;

        IF TRUNC(v_enr_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5: PASS (enrollment_id=' || v_enr_id || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5: FAIL (date=' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') || ', status=' || v_enr_status || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
    END;

    -- G6: Insert enrollment for student 1016, course 110 -> -20109 (or expected error)
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '110' OR course_id = 110;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1016, v_course_id);
        DBMS_OUTPUT.PUT_LINE('G6: FAIL (expected -20109)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G7: Update student 1049 status to 'Suspended' -> cascades to Dropped
    BEGIN
        UPDATE students
           SET status = 'Suspended'
         WHERE student_id = 1049;

        SELECT COUNT(*)
          INTO v_rows_cnt
          FROM enrollments
         WHERE student_id = 1049
           AND status = 'Dropped';

        IF v_rows_cnt >= 1 THEN
            DBMS_OUTPUT.PUT_LINE('G7: PASS (dropped=' || v_rows_cnt || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7: FAIL (dropped=' || v_rows_cnt || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL - ' || SQLERRM);
    END;

    -- G8: Insert enrollment for student 1049, course 105 -> -20102
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '105' OR course_id = 105;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1049, v_course_id);
        DBMS_OUTPUT.PUT_LINE('G8: FAIL (expected -20102)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G9: Update course 115 max_students to 3
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '115' OR course_id = 115;

        UPDATE courses
           SET max_students = 3
         WHERE course_id = v_course_id;

        SELECT max_students INTO v_max_stud FROM courses WHERE course_id = v_course_id;
        IF v_max_stud = 3 THEN
            DBMS_OUTPUT.PUT_LINE('G9: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G9: FAIL');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
    END;

    -- G10: Insert enrollment student 1020 into course 115 -> -20103
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '115' OR course_id = 115;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1020, v_course_id);
        DBMS_OUTPUT.PUT_LINE('G10: FAIL (expected -20103)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G11: Update course 115 max_students to 2 -> -20107
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '115' OR course_id = 115;

        UPDATE courses
           SET max_students = 2
         WHERE course_id = v_course_id;
        DBMS_OUTPUT.PUT_LINE('G11: FAIL (expected -20107)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G12: Update the G5 enrollment score to 87.3 -> 87.5, grade B
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '103' OR course_id = 103;
        SELECT enrollment_id
          INTO v_enr_id
          FROM enrollments
         WHERE student_id = 1010
           AND course_id = v_course_id;

        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_enr_id;

        SELECT score, grade
          INTO v_score, v_grade
          FROM enrollments
         WHERE enrollment_id = v_enr_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12: FAIL (score=' || v_score || ', grade=' || v_grade || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
    END;

    -- G13: Update enrollment 5 score to 105 -> -20104
    BEGIN
        UPDATE enrollments
           SET score = 105
         WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13: FAIL (expected -20104)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G14: Update enrollment 5 grade to 'A' -> -20105
    BEGIN
        UPDATE enrollments
           SET grade = 'A'
         WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14: FAIL (expected -20105)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G15: Delete course 101 -> -20106
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '101' OR course_id = 101;
        DELETE FROM courses WHERE course_id = v_course_id;
        DBMS_OUTPUT.PUT_LINE('G15: FAIL (expected -20106)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON -> DELETE enrollment 75 (-20108) -> Maintenance mode OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            DELETE FROM enrollments WHERE enrollment_id = 75;
            DBMS_OUTPUT.PUT_LINE('G16: FAIL (expected -20108)');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16: PASS');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
                END IF;
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action and run report_pkg.audit_report
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
      INTO v_ins_cnt, v_upd_cnt, v_del_cnt
      FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17 Audit Counts -> I = ' || v_ins_cnt || ', U = ' || v_upd_cnt || ', D = ' || v_del_cnt);

    report_pkg.audit_report(TRUNC(SYSTIMESTAMP));
END;
/

-- G18: Rollback entire test transaction and verify original state
ROLLBACK;

SELECT COUNT(*) AS enrollments_count FROM enrollments;
SELECT COUNT(*) AS students_count FROM students;
SELECT max_students AS course_115_max_students FROM courses WHERE course_code = '115' OR course_id = 115;
SELECT COUNT(*) AS audit_rows_count FROM enrollment_audit;