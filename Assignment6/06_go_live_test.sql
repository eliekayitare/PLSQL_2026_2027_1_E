SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- Script : 06_go_live_test.sql
-- Phase  : 5 - Go-Live Test Suite (G1 - G18)
-- Schema : lecturer (XEPDB1)
-- Author : Izere Umwali Christa | ID: 28285
-- ============================================================================

-- 5.1. Plain-SQL go-live tests G1 - G18 in a single transaction with dynamic IDs
DECLARE
    v_cnt            NUMBER;
    v_mismatch_cnt   NUMBER;
    v_first_name     students.first_name%TYPE;
    v_last_name      students.last_name%TYPE;
    v_email          students.email%TYPE;
    v_status         students.status%TYPE;
    v_new_stu_id     students.student_id%TYPE;
    v_target_stu_id  students.student_id%TYPE;
    v_low_gpa_stu_id students.student_id%TYPE;
    v_500_crs_id     courses.course_id%TYPE;
    v_susp_stu_id    students.student_id%TYPE;
    v_other_crs_id   courses.course_id%TYPE;
    v_cap_crs_id     courses.course_id%TYPE;
    v_full_stu_id    students.student_id%TYPE;
    v_g5_stu_id      students.student_id%TYPE;
    v_g5_crs_id      courses.course_id%TYPE;
    v_g5_enr_id      enrollments.enrollment_id%TYPE;
    v_score_enr_id   enrollments.enrollment_id%TYPE;
    v_grade_enr_id   enrollments.enrollment_id%TYPE;
    v_inuse_crs_id   courses.course_id%TYPE;
    v_maint_enr_id   enrollments.enrollment_id%TYPE;
    v_enr_date       enrollments.enrollment_date%TYPE;
    v_enr_status     enrollments.status%TYPE;
    v_enr_score      enrollments.score%TYPE;
    v_enr_grade      enrollments.grade%TYPE;
    v_ins_cnt        NUMBER;
    v_upd_cnt        NUMBER;
    v_del_cnt        NUMBER;
BEGIN
    -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_cnt := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatch_cnt
        FROM enrollments e
        WHERE e.score IS NOT NULL
          AND NVL(e.grade, '##') <> NVL(
              CASE
                  WHEN e.score >= 90 THEN 'A'
                  WHEN e.score >= 80 THEN 'B'
                  WHEN e.score >= 70 THEN 'C'
                  WHEN e.score >= 60 THEN 'D'
                  ELSE 'F'
              END,
              '##'
          );

        IF v_cnt > 0 AND v_mismatch_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'G1: PASS (rows_updated=' || v_cnt || ', grade_mismatches=' || v_mismatch_cnt || ')'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G1: FAIL (rows_updated=' || v_cnt || ', grade_mismatches=' || v_mismatch_cnt || ')'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL | ' || SQLERRM);
    END;

    -- G2: INSERT student (' jane ', ' DOE', 'Jane.Doe@Email.com', no status)
    BEGIN
        SELECT NVL(MAX(student_id), 1000) + 1 INTO v_new_stu_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email, date_of_birth, gpa)
        VALUES (v_new_stu_id, ' jane ', ' DOE', 'Jane.Doe@Email.com', DATE '2002-06-15', 3.50);

        SELECT first_name, last_name, email, status
        INTO v_first_name, v_last_name, v_email, v_status
        FROM students
        WHERE student_id = v_new_stu_id;

        IF v_first_name = 'Jane' AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com' AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE(
                'G2: PASS (' || v_first_name || ' / ' || v_last_name ||
                ' / ' || v_email || ' / ' || v_status || ')'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G2: FAIL (' || v_first_name || ' / ' || v_last_name ||
                ' / ' || v_email || ' / ' || v_status || ')'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL | ' || SQLERRM);
    END;

    -- G3: INSERT student with e-mail 'jane.doe-at-email' -> -20101
    BEGIN
        SELECT NVL(MAX(student_id), 1000) + 1 INTO v_new_stu_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email, date_of_birth, gpa, status)
        VALUES (v_new_stu_id, 'Jane', 'Doe', 'jane.doe-at-email', DATE '2002-06-15', 3.50, 'Active');

        DBMS_OUTPUT.PUT_LINE('G3: FAIL | Expected -20101 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G4: UPDATE an existing Active student SET status = 'Expelled' -> -20101
    BEGIN
        SELECT student_id
        INTO v_target_stu_id
        FROM students
        WHERE status = 'Active'
        ORDER BY student_id
        FETCH FIRST 1 ROW ONLY;

        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = v_target_stu_id;

        DBMS_OUTPUT.PUT_LINE('G4: FAIL | Expected -20101 but update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS (SQLCODE=' || SQLCODE || '; stu=' || v_target_stu_id || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G5: INSERT enrollment for an Active student & unenrolled course, no date or status
    BEGIN
        SELECT s.student_id, c.course_id
        INTO v_g5_stu_id, v_g5_crs_id
        FROM students s
        CROSS JOIN courses c
        WHERE s.status = 'Active'
          AND NVL(TO_NUMBER(REGEXP_SUBSTR(c.course_code, '[0-9]+')), 0) < 500
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = c.course_id
          )
        ORDER BY s.student_id, c.course_id
        FETCH FIRST 1 ROW ONLY;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enr_id, v_g5_stu_id, v_g5_crs_id);

        SELECT TRUNC(enrollment_date), status
        INTO v_enr_date, v_enr_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enr_id;

        IF v_enr_date = TRUNC(SYSDATE) AND v_enr_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE(
                'G5: PASS (enr_id=' || v_g5_enr_id || ', stu=' || v_g5_stu_id ||
                ', crs=' || v_g5_crs_id || ', date=' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') ||
                ', status=' || v_enr_status || ')'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G5: FAIL (date=' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') ||
                ', status=' || v_enr_status || ')'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL | ' || SQLERRM);
    END;

    -- G6: INSERT enrollment for an Active student with GPA < 3.0 into a 500-level course -> -20109
    BEGIN
        SELECT student_id
        INTO v_low_gpa_stu_id
        FROM students
        WHERE status = 'Active' AND NVL(gpa, 0) < 3.0
        ORDER BY student_id
        FETCH FIRST 1 ROW ONLY;

        SELECT course_id
        INTO v_500_crs_id
        FROM courses
        WHERE NVL(TO_NUMBER(REGEXP_SUBSTR(course_code, '[0-9]+')), 0) >= 500
        ORDER BY course_id
        FETCH FIRST 1 ROW ONLY;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_cnt FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_cnt, v_low_gpa_stu_id, v_500_crs_id);

        DBMS_OUTPUT.PUT_LINE('G6: FAIL | Expected -20109 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G6: PASS (SQLCODE=' || SQLCODE || '; stu=' || v_low_gpa_stu_id ||
                    ', crs=' || v_500_crs_id || ')'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G7: UPDATE an Active student with at least 1 Active enrollment SET status = 'Suspended'
    BEGIN
        SELECT s.student_id
        INTO v_susp_stu_id
        FROM students s
        WHERE s.status = 'Active'
          AND EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id AND e.status = 'Active'
          )
        ORDER BY s.student_id DESC
        FETCH FIRST 1 ROW ONLY;

        SELECT COUNT(*)
        INTO v_cnt
        FROM enrollments
        WHERE student_id = v_susp_stu_id AND status = 'Active';

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = v_susp_stu_id;

        IF v_cnt = 1 THEN
            DBMS_OUTPUT.PUT_LINE('G7: PASS (stu=' || v_susp_stu_id || '; 1 enrollment set to Dropped)');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G7: FAIL (stu=' || v_susp_stu_id ||
                '; expected 1 Active enrollment to drop, found ' || v_cnt || ')'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL | ' || SQLERRM);
    END;

    -- G8: INSERT enrollment for the suspended student into an unenrolled course -> -20102
    BEGIN
        SELECT c.course_id
        INTO v_other_crs_id
        FROM courses c
        WHERE NVL(TO_NUMBER(REGEXP_SUBSTR(c.course_code, '[0-9]+')), 0) < 500
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = v_susp_stu_id AND e.course_id = c.course_id
          )
        ORDER BY c.course_id
        FETCH FIRST 1 ROW ONLY;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_cnt FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_cnt, v_susp_stu_id, v_other_crs_id);

        DBMS_OUTPUT.PUT_LINE('G8: FAIL | Expected -20102 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G8: PASS (SQLCODE=' || SQLCODE || '; stu=' || v_susp_stu_id ||
                    ', crs=' || v_other_crs_id || ')'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G9: UPDATE a course with 3 Active enrollments SET max_students = 3 -> Allowed
    BEGIN
        SELECT c.course_id
        INTO v_cap_crs_id
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id AND e.status = 'Active'
        GROUP BY c.course_id
        HAVING COUNT(*) = 3
        ORDER BY c.course_id DESC
        FETCH FIRST 1 ROW ONLY;

        UPDATE courses
        SET max_students = 3
        WHERE course_id = v_cap_crs_id;

        SELECT COUNT(*)
        INTO v_cnt
        FROM enrollments
        WHERE course_id = v_cap_crs_id AND status = 'Active';

        IF v_cnt = 3 THEN
            DBMS_OUTPUT.PUT_LINE('G9: PASS (crs=' || v_cap_crs_id || '; Allowed; ' || v_cnt || ' Active enrollments)');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G9: FAIL (crs=' || v_cap_crs_id ||
                '; expected 3 Active enrollments, got ' || v_cnt || ')'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL | ' || SQLERRM);
    END;

    -- G10: INSERT enrollment into that full course for an unenrolled Active student -> -20103
    BEGIN
        SELECT s.student_id
        INTO v_full_stu_id
        FROM students s
        WHERE s.status = 'Active'
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id AND e.course_id = v_cap_crs_id
          )
        ORDER BY s.student_id
        FETCH FIRST 1 ROW ONLY;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_cnt FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id, status)
        VALUES (v_cnt, v_full_stu_id, v_cap_crs_id, 'Active');

        DBMS_OUTPUT.PUT_LINE('G10: FAIL | Expected -20103 but insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS (SQLCODE=' || SQLCODE || '; crs=' || v_cap_crs_id || '; insert undone)');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G11: UPDATE that course SET max_students = 2 -> -20107
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = v_cap_crs_id;

        DBMS_OUTPUT.PUT_LINE('G11: FAIL | Expected -20107 but update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS (SQLCODE=' || SQLCODE || '; crs=' || v_cap_crs_id || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G12: UPDATE the G5 enrollment SET score = 87.3 -> Stored as 87.5, grade B
    BEGIN
        IF v_g5_enr_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL | G5 enrollment was not created');
        ELSE
            UPDATE enrollments
            SET score = 87.3
            WHERE enrollment_id = v_g5_enr_id;

            SELECT score, grade
            INTO v_enr_score, v_enr_grade
            FROM enrollments
            WHERE enrollment_id = v_g5_enr_id;

            IF v_enr_score = 87.5 AND v_enr_grade = 'B' THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G12: PASS (enr_id=' || v_g5_enr_id ||
                    '; score=' || v_enr_score || ', grade=' || v_enr_grade || ')'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G12: FAIL (score=' || v_enr_score || ', grade=' || v_enr_grade || ')');
            END IF;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL | ' || SQLERRM);
    END;

    -- G13: UPDATE an existing scored enrollment SET score = 105 -> -20104
    BEGIN
        SELECT enrollment_id
        INTO v_score_enr_id
        FROM enrollments
        WHERE score IS NOT NULL
        ORDER BY enrollment_id
        FETCH FIRST 1 ROW ONLY;

        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = v_score_enr_id;

        DBMS_OUTPUT.PUT_LINE('G13: FAIL | Expected -20104 but update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS (SQLCODE=' || SQLCODE || '; enr_id=' || v_score_enr_id || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G14: UPDATE an enrollment's grade directly without changing score -> -20105
    BEGIN
        SELECT enrollment_id, grade
        INTO v_grade_enr_id, v_enr_grade
        FROM enrollments
        WHERE score IS NOT NULL
          AND grade IS NOT NULL
        ORDER BY enrollment_id
        FETCH FIRST 1 ROW ONLY;

        IF v_enr_grade <> 'A' THEN
            UPDATE enrollments
            SET grade = 'A'
            WHERE enrollment_id = v_grade_enr_id;
        ELSE
            UPDATE enrollments
            SET grade = 'B'
            WHERE enrollment_id = v_grade_enr_id;
        END IF;

        DBMS_OUTPUT.PUT_LINE('G14: FAIL | Expected -20105 but update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS (SQLCODE=' || SQLCODE || '; enr_id=' || v_grade_enr_id || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G15: DELETE a course that has existing enrollments -> -20106
    BEGIN
        SELECT c.course_id
        INTO v_inuse_crs_id
        FROM courses c
        WHERE EXISTS (
            SELECT 1 FROM enrollments e WHERE e.course_id = c.course_id
        )
        ORDER BY c.course_id
        FETCH FIRST 1 ROW ONLY;

        DELETE FROM courses
        WHERE course_id = v_inuse_crs_id;

        DBMS_OUTPUT.PUT_LINE('G15: FAIL | Expected -20106 but delete succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS (SQLCODE=' || SQLCODE || '; crs=' || v_inuse_crs_id || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode on, then DELETE an enrollment, then maintenance mode off -> -20108
    BEGIN
        SELECT enrollment_id
        INTO v_maint_enr_id
        FROM enrollments
        ORDER BY enrollment_id DESC
        FETCH FIRST 1 ROW ONLY;

        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = v_maint_enr_id;

            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('G16: FAIL | Expected -20108 but delete succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                trg_support_pkg.set_maintenance_mode(FALSE);
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'G16: PASS (SQLCODE=' || SQLCODE || '; enr_id=' ||
                        v_maint_enr_id || '; maintenance mode off)'
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16: FAIL | ' || SQLERRM);
                END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('G16: FAIL | ' || SQLERRM);
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action and call report_pkg.audit_report
    BEGIN
        SELECT
            NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
        INTO v_ins_cnt, v_upd_cnt, v_del_cnt
        FROM enrollment_audit;

        DBMS_OUTPUT.PUT_LINE('G17: I = ' || v_ins_cnt || ', U = ' || v_upd_cnt || ', D = ' || v_del_cnt);
        report_pkg.audit_report(TRUNC(SYSTIMESTAMP));
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G17: FAIL | ' || SQLERRM);
    END;
END;
/

ROLLBACK;

-- G18: Prove data is back to original state after ROLLBACK
SELECT
    (SELECT COUNT(*) FROM enrollments) AS enrollments_count,
    (SELECT COUNT(*) FROM students) AS students_count,
    (SELECT COUNT(*) FROM courses) AS courses_count,
    (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
    (SELECT COUNT(*) FROM enrollment_audit) AS audit_rows_count
FROM dual;