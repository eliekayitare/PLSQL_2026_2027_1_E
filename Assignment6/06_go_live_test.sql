-- ===========================================
-- File    : 06_go_live_test.sql
-- Purpose : Prove database triggers enforce rules
--           when users execute direct SQL.
-- Rules   : R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- ===========================================

SET SERVEROUTPUT ON;

-- Run the entire file with F5 (Run Script).
-- This file contains no DDL. All data changes are rolled back.

DECLARE
    v_audit_start_id   NUMBER;
    v_g5_enrollment_id ENROLLMENTS.enrollment_id%TYPE;
    v_enrollment_5_id  ENROLLMENTS.enrollment_id%TYPE;
    v_g2_student_id    STUDENTS.student_id%TYPE;
    v_rows             NUMBER;
    v_count            NUMBER;
    v_active_count     NUMBER;
    v_insert_count     NUMBER;
    v_update_count     NUMBER;
    v_delete_count     NUMBER;
    v_score            ENROLLMENTS.score%TYPE;
    v_grade            ENROLLMENTS.grade%TYPE;
    v_status           ENROLLMENTS.status%TYPE;
    v_date             ENROLLMENTS.enrollment_date%TYPE;
    v_capacity         COURSES.max_students%TYPE;
    v_first_name       STUDENTS.first_name%TYPE;
    v_last_name        STUDENTS.last_name%TYPE;
    v_email            STUDENTS.email%TYPE;
BEGIN
    -- Save audit ID boundary so G17 counts only this run.
    SELECT NVL(MAX(audit_id), 0)
    INTO v_audit_start_id
    FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('===== PHASE 5.1: GO-LIVE TEST =====');

    -- G1: Recalculate grades for all enrollments with a score.
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments e
        WHERE e.grade IS NOT NULL
          AND (
              e.score IS NULL
              OR e.grade <>
                  CASE
                      WHEN e.score >= 90 THEN 'A'
                      WHEN e.score >= 80 THEN 'B'
                      WHEN e.score >= 70 THEN 'C'
                      WHEN e.score >= 60 THEN 'D'
                      WHEN e.score IS NOT NULL THEN 'F'
                      ELSE NULL
                  END
          );

        DBMS_OUTPUT.PUT_LINE(
            'G1: rows updated=' || v_rows ||
            '; grade mismatches=' || v_count
        );

        IF v_rows = 71 AND v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1 PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: expected 71 updates and 0 mismatches.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;

    -- G2: Student trigger trims names, lowercases email and defaults status.
    BEGIN
        INSERT INTO students (first_name, last_name, email)
        VALUES ('  jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT student_id, first_name, last_name, email, status
        INTO v_g2_student_id, v_first_name, v_last_name, v_email, v_status
        FROM students
        WHERE email = 'jane.doe@email.com';

        IF v_first_name = 'Jane'
           AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com'
           AND v_status = 'Active'
        THEN
            DBMS_OUTPUT.PUT_LINE(
                'G2 PASS: student ' || v_g2_student_id ||
                ' stored as Jane / Doe / jane.doe@email.com / Active'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: stored values did not match.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;

    -- G3: Invalid email must raise -20101.
    BEGIN
        INSERT INTO students (first_name, last_name, email)
        VALUES ('Jane', 'Invalid', 'jane.doe-at-email');

        DBMS_OUTPUT.PUT_LINE('G3 FAIL: invalid email was accepted.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G4: Invalid student status must raise -20101.
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        IF SQL%ROWCOUNT = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G4 FAIL: student 1001 was not found.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 FAIL: invalid status was accepted.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment and save its generated ID for G12.
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1010, 103)
        RETURNING enrollment_id INTO v_g5_enrollment_id;

        SELECT enrollment_date, status
        INTO v_date, v_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id;

        IF v_date = TRUNC(SYSDATE) AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE(
                'G5 PASS: enrollment ID ' || v_g5_enrollment_id ||
                ' has today''s date and Active status.'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: date/status defaults are incorrect.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;

    -- G6: Low GPA enrollment must raise -20109.
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1016, 110);

        DBMS_OUTPUT.PUT_LINE('G6 FAIL: low-GPA enrollment was accepted.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G7: Suspending student 1049 cascades Active enrollments to Dropped.
    BEGIN
        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE(
            'G7: student rows updated=' || v_rows ||
            '; Dropped enrollments now=' || v_count
        );

        IF v_rows = 1 AND v_count >= 1 THEN
            DBMS_OUTPUT.PUT_LINE('G7 PASS: status cascade occurred.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G7 FAIL/CHECK: expected one student update and one dropped enrollment.'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;

    -- G8: Suspended student cannot enroll; expect -20102.
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1049, 105);

        DBMS_OUTPUT.PUT_LINE('G8 FAIL: suspended student was enrolled.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G9: Capacity 3 is allowed when exactly 3 enrollments are Active.
    BEGIN
        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = 115
          AND status = 'Active';

        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        v_rows := SQL%ROWCOUNT;

        IF v_rows = 1 AND v_active_count = 3 THEN
            DBMS_OUTPUT.PUT_LINE('G9 PASS: capacity set to 3 with 3 Active enrollments.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G9 CHECK: Active enrollments before update=' || v_active_count ||
                '; course rows updated=' || v_rows
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;

    -- G10: Fourth Active enrollment must raise -20103.
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1020, 115);

        DBMS_OUTPUT.PUT_LINE('G10 FAIL: full course accepted another enrollment.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G11: Capacity below active enrollment count must raise -20107.
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G11 FAIL: capacity below active count was accepted.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G12: G5 enrollment score 87.3 should round to 87.5, grade B.
    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enrollment_id;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12 PASS: score=87.5; grade=B.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G12 FAIL: actual score=' || v_score ||
                '; actual grade=' || v_grade
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- Find the row with enrollment_id 5 using SQL, then use the
    -- selected variable in G13 and G14 UPDATE statements.
    BEGIN
        SELECT enrollment_id
        INTO v_enrollment_5_id
        FROM enrollments
        WHERE enrollment_id = 5;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_enrollment_5_id := NULL;
            DBMS_OUTPUT.PUT_LINE('Enrollment ID 5 was not found; G13/G14 cannot run.');
    END;

    -- G13: Invalid score must raise -20104.
    BEGIN
        IF v_enrollment_5_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('G13 FAIL: target enrollment was not found.');
        ELSE
            UPDATE enrollments
            SET score = 105
            WHERE enrollment_id = v_enrollment_5_id;

            DBMS_OUTPUT.PUT_LINE('G13 FAIL: invalid score was accepted.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G14: Independent grade change must raise -20105.
    BEGIN
        IF v_enrollment_5_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('G14 FAIL: target enrollment was not found.');
        ELSE
            UPDATE enrollments
            SET grade = 'A'
            WHERE enrollment_id = v_enrollment_5_id;

            DBMS_OUTPUT.PUT_LINE('G14 FAIL: independent grade change was accepted.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G15: Course with enrollments cannot be deleted; expect -20106.
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('G15 FAIL: course with enrollments was deleted.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode blocks DELETE with -20108.
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DBMS_OUTPUT.PUT_LINE('G16 maintenance mode ON.');

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE('G16 FAIL: delete was allowed during maintenance.');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16 PASS: maintenance mode blocked DELETE.');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16 maintenance mode OFF.');
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
    END;

    -- G17: Count audit actions created during this test only.
    BEGIN
        SELECT
            NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
        INTO v_insert_count, v_update_count, v_delete_count
        FROM enrollment_audit
        WHERE audit_id > v_audit_start_id;

        DBMS_OUTPUT.PUT_LINE(
            'G17 audit counts: I=' || v_insert_count ||
            ', U=' || v_update_count ||
            ', D=' || v_delete_count
        );

        IF v_insert_count = 1
           AND v_update_count = 73
           AND v_delete_count = 0
        THEN
            DBMS_OUTPUT.PUT_LINE('G17 PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G17 FAIL: expected I=1, U=73, D=0.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G17 FAIL: ' || SQLERRM);
    END;

    -- Required audit report, executed before rollback.
    DBMS_OUTPUT.PUT_LINE('===== AUDIT REPORT BEFORE ROLLBACK =====');
    report_pkg.audit_report(
        CAST(SYSTIMESTAMP - INTERVAL '1' DAY AS TIMESTAMP)
    );

    -- G18: Roll back all data changes from the Go-Live tests.
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('G18: ROLLBACK completed.');

    SELECT COUNT(*) INTO v_count FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('Enrollments after rollback: ' || v_count);

    SELECT COUNT(*) INTO v_count FROM students;
    DBMS_OUTPUT.PUT_LINE('Students after rollback: ' || v_count);

    SELECT max_students
    INTO v_capacity
    FROM courses
    WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Course 115 capacity after rollback: ' || v_capacity);

    SELECT COUNT(*) INTO v_count FROM enrollment_audit;
    DBMS_OUTPUT.PUT_LINE('Audit rows after rollback: ' || v_count);

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G18 PASS: no audit rows remain.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G18 FAIL: audit rows remain.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('===== PHASE 5.1 FINISHED =====');
END;
/

-- G18: SQL verification after ROLLBACK.
-- Expected baseline: 75 enrollments, 50 students, course 115 capacity 35,
-- and zero audit rows (assuming ENROLLMENT_AUDIT was empty at the start).

SELECT COUNT(*) AS enrollments_after_rollback
FROM enrollments;

SELECT COUNT(*) AS students_after_rollback
FROM students;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS audit_rows_after_rollback
FROM enrollment_audit;

-- Expected to return no rows if the audit table was initially empty.
SELECT *
FROM enrollment_audit;
