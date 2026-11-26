
-- ============================================================
-- INSY 8311 - ASSIGNMENT 6
-- PHASE 5: GO-LIVE INTEGRATION TEST
--
-- File: 06_go_live_test.sql
-- Author: ISARO ROXANE
-- Student ID: 28762
-- Schema: LECTURER
-- Database: XEPDB1
--
-- PURPOSE:
-- Test the Registrar database protection rules using
-- ordinary SQL statements.
--
-- G1-G18 are tested in one transaction.
-- All test changes are rolled back at the end.
--
-- IMPORTANT:
-- Do not COMMIT this test.
-- ============================================================

SET SERVEROUTPUT ON;
SET LINESIZE 180;
SET PAGESIZE 100;

PROMPT
PROMPT ==========================================
PROMPT PHASE 5 - GO-LIVE TEST
PROMPT ==========================================

DECLARE

    v_test_start          TIMESTAMP := SYSTIMESTAMP;

    v_g2_student_id       students.student_id%TYPE;
    v_g3_student_id       students.student_id%TYPE;
    v_g5_enrollment_id    enrollments.enrollment_id%TYPE;

    v_count               NUMBER := 0;
    v_mismatch_count      NUMBER := 0;
    v_active_count        NUMBER := 0;
    v_row_count           NUMBER := 0;

    v_inserts             NUMBER := 0;
    v_updates             NUMBER := 0;
    v_deletes             NUMBER := 0;

    v_g1_rows             NUMBER := 0;
    v_g7_dropped          NUMBER := 0;

BEGIN

    DBMS_OUTPUT.PUT_LINE('GO-LIVE TEST STARTED');
    DBMS_OUTPUT.PUT_LINE('==========================================');


    -- ========================================================
    -- G1: REPAIR EXISTING GRADE MISMATCHES
    -- Expected: 71 score rows updated; zero mismatches.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G1 - REPAIR GRADE MISMATCHES');

    BEGIN

        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_g1_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatch_count
        FROM (
            SELECT
                grade,
                CASE
                    WHEN score >= 90 THEN 'A'
                    WHEN score >= 80 THEN 'B'
                    WHEN score >= 70 THEN 'C'
                    WHEN score >= 60 THEN 'D'
                    ELSE 'F'
                END AS correct_grade
            FROM enrollments
            WHERE score IS NOT NULL
        )
        WHERE grade <> correct_grade;

        DBMS_OUTPUT.PUT_LINE('Rows updated: ' || v_g1_rows);
        DBMS_OUTPUT.PUT_LINE(
            'Remaining mismatches: ' || v_mismatch_count
        );

        IF v_g1_rows = 71 AND v_mismatch_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('PASS - G1');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - G1');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL - G1: ' || SQLERRM);
    END;


    -- ========================================================
    -- G2: STUDENT FORMATTING AND DEFAULT STATUS
    -- Expected: Jane Doe, lowercase email, Active.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G2 - STUDENT FORMATTING');

    BEGIN

        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_g2_student_id
        FROM students;

        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            v_g2_student_id,
            '  jane ',
            ' DOE',
            'Jane.Doe@Email.com'
        );

        SELECT COUNT(*)
        INTO v_count
        FROM students
        WHERE student_id = v_g2_student_id
        AND first_name = 'Jane'
        AND last_name = 'Doe'
        AND email = 'jane.doe@email.com'
        AND status = 'Active';

        IF v_count = 1 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS - G2: Jane Doe, jane.doe@email.com, Active'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - G2');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL - G2: ' || SQLERRM);
    END;


    -- ========================================================
    -- G3: INVALID STUDENT EMAIL
    -- Expected: -20101.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G3 - INVALID STUDENT EMAIL');

    BEGIN

        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_g3_student_id
        FROM students;

        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            v_g3_student_id,
            'Invalid',
            'Email',
            'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G3: Invalid email was accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G3');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G3: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G4: INVALID STUDENT STATUS
    -- Expected: -20101.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G4 - INVALID STUDENT STATUS');

    BEGIN

        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G4: Invalid status was accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G4');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G4: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G5: ENROLLMENT DEFAULTS
    -- Expected: date defaults to today, status Active.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G5 - ENROLLMENT DEFAULTS');

    BEGIN

        v_g5_enrollment_id := enrollment_seq.NEXTVAL;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_g5_enrollment_id,
            1010,
            103
        );

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id
        AND TRUNC(enrollment_date) = TRUNC(SYSDATE)
        AND status = 'Active';

        IF v_count = 1 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS - G5: Enrollment defaults verified'
            );
            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ID: ' || v_g5_enrollment_id
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - G5');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL - G5: ' || SQLERRM);
    END;


    -- ========================================================
    -- G6: 500-LEVEL COURSE GPA CHECK
    -- Expected: -20109.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G6 - 500-LEVEL GPA CHECK');

    BEGIN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1016,
            110
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G6: Low GPA enrollment was accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G6');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G6: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G7: STUDENT STATUS CASCADE
    -- Expected: student 1049 becomes Suspended.
    -- Active enrollments become Dropped.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G7 - STATUS CASCADE');

    BEGIN

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_g7_dropped
        FROM enrollments
        WHERE student_id = 1049
        AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE(
            'Dropped enrollments: ' || v_g7_dropped
        );

        IF v_g7_dropped >= 1 THEN
            DBMS_OUTPUT.PUT_LINE('PASS - G7');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - G7');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL - G7: ' || SQLERRM);
    END;


    -- ========================================================
    -- G8: NON-ACTIVE STUDENT ENROLLMENT
    -- Expected: -20102.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G8 - NON-ACTIVE STUDENT ENROLLMENT'
    );

    BEGIN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1049,
            105
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G8: Enrollment was accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G8');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G8: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G9: ALLOW CAPACITY REDUCTION TO 3
    -- Expected: allowed when exactly 3 active enrollments exist.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G9 - CAPACITY REDUCTION TO 3'
    );

    BEGIN

        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = 115
        AND status = 'Active';

        IF v_active_count = 3 THEN

            UPDATE courses
            SET max_students = 3
            WHERE course_id = 115;

            DBMS_OUTPUT.PUT_LINE('PASS - G9');

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'CHECK G9: Expected 3 active enrollments, found ' ||
                v_active_count
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL - G9: ' || SQLERRM);
    END;


    -- ========================================================
    -- G10: COURSE CAPACITY ENFORCEMENT
    -- Expected: -20103.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G10 - COURSE CAPACITY ENFORCEMENT'
    );

    BEGIN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1020,
            115
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G10: Excess enrollment accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G10');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G10: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G11: CAPACITY BELOW ACTIVE ENROLLMENTS
    -- Expected: -20107.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G11 - CAPACITY TOO LOW'
    );

    BEGIN

        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G11: Capacity reduction accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G11');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G11: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G12: SCORE ROUNDING AND GRADE DERIVATION
    -- Expected: score 87.5, grade B.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G12 - SCORE ROUNDING AND GRADE'
    );

    BEGIN

        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enrollment_id;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id
        AND score = 87.5
        AND grade = 'B';

        IF v_count = 1 THEN
            DBMS_OUTPUT.PUT_LINE('PASS - G12');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - G12');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL - G12: ' || SQLERRM);
    END;


    -- ========================================================
    -- G13: INVALID SCORE
    -- Expected: -20104.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G13 - INVALID SCORE');

    BEGIN

        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G13: Invalid score accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G13');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G13: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G14: INDEPENDENT GRADE CHANGE
    -- Expected: -20105.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G14 - INDEPENDENT GRADE CHANGE'
    );

    BEGIN

        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G14: Grade-only update accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G14');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G14: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G15: PREVENT COURSE DELETION
    -- Expected: -20106.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G15 - PREVENT COURSE DELETION'
    );

    BEGIN

        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL - G15: Course deletion accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('PASS - G15');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL - G15: ' || SQLERRM
                );
            END IF;
    END;


    -- ========================================================
    -- G16: MAINTENANCE MODE PROTECTION
    -- Expected: -20108.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G16 - MAINTENANCE MODE'
    );

    BEGIN

        trg_support_pkg.set_maintenance_mode(TRUE);

        DBMS_OUTPUT.PUT_LINE('Maintenance mode ON.');

        BEGIN

            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE(
                'FAIL - G16: Delete was allowed'
            );

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('PASS - G16');
                    DBMS_OUTPUT.PUT_LINE(SQLERRM);
                ELSE
                    DBMS_OUTPUT.PUT_LINE(
                        'FAIL - G16: ' || SQLERRM
                    );
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);

        DBMS_OUTPUT.PUT_LINE('Maintenance mode OFF.');

    EXCEPTION
        WHEN OTHERS THEN

            trg_support_pkg.set_maintenance_mode(FALSE);

            DBMS_OUTPUT.PUT_LINE(
                'FAIL - G16: ' || SQLERRM
            );

    END;


    -- ========================================================
    -- G17: AUDIT COUNTS BY ACTION
    -- Counts audit rows generated during this test.
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G17 - AUDIT COUNTS BY ACTION'
    );

    SELECT
        NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO
        v_inserts,
        v_updates,
        v_deletes
    FROM enrollment_audit
    WHERE changed_at >= v_test_start;

    DBMS_OUTPUT.PUT_LINE('INSERT count: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('UPDATE count: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('DELETE count: ' || v_deletes);

    DBMS_OUTPUT.PUT_LINE('PASS - G17 audit counts retrieved');


    -- ========================================================
    -- G18: DISPLAY AUDIT REPORT
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'G18 - AUDIT REPORT'
    );

    report_pkg.audit_report(v_test_start);

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'ALL GO-LIVE TESTS HAVE FINISHED.'
    );

END;
/

-- ============================================================
-- PART 2: ROLLBACK ALL TEST CHANGES
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 5 - ROLLBACK
PROMPT ==========================================

ROLLBACK;


-- ============================================================
-- PART 3: VERIFY ORIGINAL DATABASE STATE
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 5 - FINAL DATABASE VERIFICATION
PROMPT ==========================================

PROMPT Expected original enrollment count: 75

SELECT COUNT(*) AS total_enrollments
FROM enrollments;


PROMPT Expected original student count: 50

SELECT COUNT(*) AS total_students
FROM students;


PROMPT Expected original course 115 capacity: 35

SELECT
    course_id,
    course_code,
    max_students
FROM courses
WHERE course_id = 115;


PROMPT Expected audit records after rollback: 0

SELECT COUNT(*) AS remaining_audit_rows
FROM enrollment_audit;


PROMPT Expected student 1049 status: Active

SELECT
    student_id,
    first_name,
    last_name,
    status
FROM students
WHERE student_id = 1049;


PROMPT Expected maintenance mode: OFF

BEGIN

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE(
            'FAIL - Maintenance mode is ON.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'PASS - Maintenance mode is OFF.'
        );
    END IF;

END;
/

PROMPT
PROMPT ==========================================
PROMPT PHASE 5 GO-LIVE TEST COMPLETED
PROMPT ==========================================
