
-- PHASE 5.1: GO-LIVE TEST
--  06_go_live_test.sql
-- Author: Gisele Ihimbazwe
-- Student ID: 28390

SET SERVEROUTPUT ON

DECLARE
    v_rows             NUMBER;
    v_mismatches       NUMBER;

    v_stu_id           students.student_id%TYPE;
    v_enr_g5_id        enrollments.enrollment_id%TYPE;

    v_crs_110_id       courses.course_id%TYPE;
    v_crs_105_id       courses.course_id%TYPE;
    v_crs_115_id       courses.course_id%TYPE;
    v_crs_101_id       courses.course_id%TYPE;

    v_ins_cnt          NUMBER;
    v_upd_cnt          NUMBER;
    v_del_cnt          NUMBER;

    v_ins_before       NUMBER;
    v_upd_before       NUMBER;
    v_del_before       NUMBER;

    v_active_before    NUMBER;
    v_active_after     NUMBER;
    v_dropped_count    NUMBER;

    v_score            enrollments.score%TYPE;
    v_grade            enrollments.grade%TYPE;

    v_student_status   students.status%TYPE;
    v_enrollment_date  enrollments.enrollment_date%TYPE;
    v_enrollment_status enrollments.status%TYPE;

    v_run_started      TIMESTAMP := SYSTIMESTAMP;

   

    PROCEDURE check_err(
        p_test          IN VARCHAR2,
        p_expected_code IN PLS_INTEGER,
        p_actual_code   IN PLS_INTEGER,
        p_errm          IN VARCHAR2
    ) IS
    BEGIN
        IF p_actual_code = p_expected_code THEN

            DBMS_OUTPUT.PUT_LINE(
                p_test || ': PASS - Expected error received (' ||
                p_actual_code || ')'
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                p_test || ': FAIL - Expected ' ||
                p_expected_code || ', received ' ||
                p_actual_code || ' | ' || p_errm
            );

        END IF;
    END check_err;

BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('       REGISTRAR GO-LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('========================================');

  
    SELECT course_id INTO v_crs_110_id
    FROM courses
    WHERE course_id = 110;

    SELECT course_id INTO v_crs_105_id
    FROM courses
    WHERE course_id = 105;

    SELECT course_id INTO v_crs_115_id
    FROM courses
    WHERE course_id = 115;

    SELECT course_id INTO v_crs_101_id
    FROM courses
    WHERE course_id = 101;


    -- RECORD INITIAL AUDIT COUNTS
    -- Used by G17 to count only this test's audit records.
  

    SELECT
        NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO
        v_ins_before,
        v_upd_before,
        v_del_before
    FROM enrollment_audit;


    -- ========================================================
    -- G1: RECALCULATE ALL EXISTING GRADES
    -- Expected: 71 rows updated and 0 grade mismatches.
    -- Rule: R5
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G1: Grade recalculation ---');

    BEGIN

        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatches
        FROM enrollments e
        WHERE e.score IS NOT NULL
          AND NVL(e.grade, '#') <>
              NVL(
                  CASE
                      WHEN e.score >= 90 THEN 'A'
                      WHEN e.score >= 80 THEN 'B'
                      WHEN e.score >= 70 THEN 'C'
                      WHEN e.score >= 60 THEN 'D'
                      ELSE 'F'
                  END,
                  '#'
              );

        IF v_rows = 71 AND v_mismatches = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                'G1: PASS - Rows updated: ' || v_rows ||
                ', Grade mismatches: ' || v_mismatches
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'G1: FAIL - Rows updated: ' || v_rows ||
                ', Grade mismatches: ' || v_mismatches
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL - ' || SQLERRM);
    END;


   
    -- G2: INSERT STUDENT WITH MIXED-CASE INFORMATION
    -- Expected: Jane / Doe / jane.doe@email.com / Active
    -- Rule: R1
   

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G2: Student formatting ---');

    BEGIN

        INSERT INTO students (
            first_name,
            last_name,
            email
        )
        VALUES (
            '   jane ',
            'DOE',
            'Jane.Doe@Email.com'
        )
        RETURNING student_id INTO v_stu_id;

        SELECT first_name, last_name, email, status
        INTO
            v_student_status,
            v_enrollment_status,
            v_score,
            v_grade
        FROM (
            SELECT first_name, last_name, email, status
            FROM students
            WHERE student_id = v_stu_id
        );

        IF v_student_status = 'Jane'
           AND v_enrollment_status = 'Doe'
           AND v_score = 'jane.doe@email.com'
           AND v_grade = 'Active' THEN

            DBMS_OUTPUT.PUT_LINE(
                'G2: PASS - Jane / Doe / jane.doe@email.com / Active'
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'G2: FAIL - Student information was not formatted correctly.'
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
    END;


    -
    -- G3: REJECT INVALID STUDENT EMAIL
    -- Expected: -20101
    -- Rule: R1
   

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G3: Invalid email ---');

    BEGIN

        INSERT INTO students (
            first_name,
            last_name,
            email,
            status
        )
        VALUES (
            'Test',
            'User',
            'jane.doe-at-email',
            'Active'
        );

        DBMS_OUTPUT.PUT_LINE('G3: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G3',
                trg_support_pkg.c_err_invalid_student,
                SQLCODE,
                SQLERRM
            );

    END;


   
    -- G4: REJECT INVALID STUDENT STATUS
    -- Expected: -20101
    -- Rule: R1
   

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G4: Invalid student status ---');

    BEGIN

        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G4',
                trg_support_pkg.c_err_invalid_student,
                SQLCODE,
                SQLERRM
            );

    END;


  
    -- G5: INSERT ENROLLMENT WITHOUT DATE OR STATUS
    -- Expected: Today's date and Active status.
    -- Rule: R2
  

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G5: Enrollment defaults ---');

    BEGIN

        INSERT INTO enrollments (
            student_id,
            course_id
        )
        VALUES (
            1010,
            103
        )
        RETURNING enrollment_id INTO v_enr_g5_id;

        SELECT enrollment_date, status
        INTO v_enrollment_date, v_enrollment_status
        FROM enrollments
        WHERE enrollment_id = v_enr_g5_id;

        IF TRUNC(v_enrollment_date) = TRUNC(SYSDATE)
           AND v_enrollment_status = 'Active' THEN

            DBMS_OUTPUT.PUT_LINE(
                'G5: PASS - Enrollment ID: ' || v_enr_g5_id ||
                ', Date: ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD') ||
                ', Status: ' || v_enrollment_status
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'G5: FAIL - Incorrect enrollment defaults.'
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
    END;


   
    -- G6: REJECT LOW GPA FOR A 500-LEVEL COURSE
    -- Expected: -20109
    -- Rule: R11


    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G6: GPA restriction ---');

    BEGIN

        INSERT INTO enrollments (
            student_id,
            course_id
        )
        VALUES (
            1016,
            v_crs_110_id
        );

        DBMS_OUTPUT.PUT_LINE('G6: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G6',
                trg_support_pkg.c_err_gpa_too_low,
                SQLCODE,
                SQLERRM
            );

    END;


    -- G7: CHANGE STUDENT STATUS AND TEST CASCADE
    -- Expected: 1 active enrollment becomes Dropped.
    -- Rule: R8
   

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G7: Student status cascade ---');

    BEGIN

        SELECT COUNT(*)
        INTO v_active_before
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Active';

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_active_after
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Active';

        v_dropped_count := v_active_before - v_active_after;

        IF v_dropped_count = 1 THEN

            DBMS_OUTPUT.PUT_LINE(
                'G7: PASS - ' || v_dropped_count ||
                ' enrollment set to Dropped.'
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'G7: FAIL - Expected 1 enrollment to be dropped, but ' ||
                v_dropped_count || ' were changed.'
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL - ' || SQLERRM);
    END;


   
    -- G8: REJECT ENROLLMENT FOR NON-ACTIVE STUDENT
    -- Expected: -20102
    -- Rule: R3


    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G8: Non-active student ---');

    BEGIN

        INSERT INTO enrollments (
            student_id,
            course_id
        )
        VALUES (
            1049,
            v_crs_105_id
        );

        DBMS_OUTPUT.PUT_LINE('G8: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G8',
                trg_support_pkg.c_err_student_not_active,
                SQLCODE,
                SQLERRM
            );

    END;


 
    -- G9: REDUCE COURSE CAPACITY TO THREE
    -- Expected: Allowed (3 Active enrollments).
    -- Rule: R9
    -

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G9: Course capacity update ---');

    BEGIN

        UPDATE courses
        SET max_students = 3
        WHERE course_id = v_crs_115_id;

        SELECT COUNT(*)
        INTO v_rows
        FROM enrollments
        WHERE course_id = v_crs_115_id
          AND status = 'Active';

        IF SQL%ROWCOUNT = 0 THEN
            NULL;
        END IF;

        IF v_rows = 3 THEN

            DBMS_OUTPUT.PUT_LINE(
                'G9: PASS - Course 115 has ' || v_rows ||
                ' Active enrollments and capacity 3.'
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'G9: FAIL - Expected 3 Active enrollments, found ' ||
                v_rows
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
    END;


    
    -- G10: REJECT ENROLLMENT WHEN COURSE IS FULL
    -- Expected: -20103
    -- Rule: R4
    

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G10: Course full ---');

    BEGIN

        INSERT INTO enrollments (
            student_id,
            course_id
        )
        VALUES (
            1020,
            v_crs_115_id
        );

        DBMS_OUTPUT.PUT_LINE('G10: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G10',
                trg_support_pkg.c_err_course_full,
                SQLCODE,
                SQLERRM
            );

    END;


   
    -- G11: REJECT CAPACITY BELOW ACTIVE ENROLLMENT COUNT
    -- Expected: -20107
    -- Rule: R9
    

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G11: Capacity too low ---');

    BEGIN

        UPDATE courses
        SET max_students = 2
        WHERE course_id = v_crs_115_id;

        DBMS_OUTPUT.PUT_LINE('G11: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G11',
                trg_support_pkg.c_err_capacity_too_low,
                SQLCODE,
                SQLERRM
            );

    END;


    
    -- G12: TEST SCORE ROUNDING AND AUTOMATIC LETTER GRADE
    -- Expected: Score 87.5 and grade B.
    -- Rule: R5
   

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G12: Score rounding ---');

    BEGIN

        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_enr_g5_id;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_enr_g5_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN

            DBMS_OUTPUT.PUT_LINE(
                'G12: PASS - Score: ' || v_score ||
                ', Grade: ' || v_grade
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'G12: FAIL - Score: ' || v_score ||
                ', Grade: ' || v_grade
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
    END;


  
    -- G13: REJECT SCORE ABOVE 100
    -- Expected: -20104
    -- Rule: R5
   

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G13: Invalid score ---');

    BEGIN

        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G13: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G13',
                trg_support_pkg.c_err_invalid_score,
                SQLCODE,
                SQLERRM
            );

    END;


    
    -- G14: REJECT DIRECT LETTER GRADE CHANGE
    -- Expected: -20105
    -- Rule: R6
    

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G14: Direct grade change ---');

    BEGIN

        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G14: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G14',
                trg_support_pkg.c_err_grade_change,
                SQLCODE,
                SQLERRM
            );

    END;


    -- ========================================================
    -- G15: REJECT DELETION OF COURSE WITH ENROLLMENTS
    -- Expected: -20106
    -- Rule: R9
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G15: Course deletion protection ---');

    BEGIN

        DELETE FROM courses
        WHERE course_id = v_crs_101_id;

        DBMS_OUTPUT.PUT_LINE('G15: FAIL - No error was raised.');

    EXCEPTION
        WHEN OTHERS THEN

            check_err(
                'G15',
                trg_support_pkg.c_err_course_in_use,
                SQLCODE,
                SQLERRM
            );

    END;


    -- ========================================================
    -- G16: TEST MAINTENANCE MODE
    -- Expected: -20108
    -- Rule: R10
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G16: Maintenance mode ---');

    BEGIN

        -- Switch maintenance mode ON
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN

            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE(
                'G16: FAIL - Delete was allowed during maintenance mode.'
            );

        EXCEPTION
            WHEN OTHERS THEN

                check_err(
                    'G16',
                    trg_support_pkg.c_err_maintenance_mode,
                    SQLCODE,
                    SQLERRM
                );

        END;

        -- Switch maintenance mode OFF
        trg_support_pkg.set_maintenance_mode(FALSE);

        DBMS_OUTPUT.PUT_LINE(
            'G16: Maintenance mode switched OFF.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            trg_support_pkg.set_maintenance_mode(FALSE);

            DBMS_OUTPUT.PUT_LINE(
                'G16: FAIL - ' || SQLERRM
            );

    END;


    -- ========================================================
    -- G17: VERIFY AUDIT RECORDS
    -- Expected: I = 1, U = 73, D = 0.
    -- Rule: R7
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- G17: Audit verification ---');

    BEGIN

        SELECT
            NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
        INTO
            v_ins_cnt,
            v_upd_cnt,
            v_del_cnt
        FROM enrollment_audit;

        -- Calculate records created during this Go-Live run
        v_ins_cnt := v_ins_cnt - v_ins_before;
        v_upd_cnt := v_upd_cnt - v_upd_before;
        v_del_cnt := v_del_cnt - v_del_before;

        DBMS_OUTPUT.PUT_LINE(
            'G17: Inserted (I) = ' || v_ins_cnt
        );

        DBMS_OUTPUT.PUT_LINE(
            'G17: Updated (U) = ' || v_upd_cnt
        );

        DBMS_OUTPUT.PUT_LINE(
            'G17: Deleted (D) = ' || v_del_cnt
        );

        IF v_ins_cnt = 1
           AND v_upd_cnt = 73
           AND v_del_cnt = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                'G17: PASS - Audit counts match expected results.'
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'G17: FAIL - Audit counts do not match expected results.'
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G17: FAIL - ' || SQLERRM);
    END;


  

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- AUDIT REPORT ---');

    BEGIN

        report_pkg.audit_report(v_run_started);

    EXCEPTION
        WHEN OTHERS THEN

            DBMS_OUTPUT.PUT_LINE(
                'AUDIT REPORT ERROR: ' || SQLERRM
            );

    END;


   
    -- END OF G1-G17

    DBMS_OUTPUT.PUT_LINE(CHR(10));
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('G1-G17 TEST EXECUTION COMPLETED');
    DBMS_OUTPUT.PUT_LINE('Proceeding to G18: ROLLBACK.');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/

-- ============================================================
-- G18: ROLLBACK AND VERIFY ORIGINAL DATABASE STATE


ROLLBACK;



 G18: ROLLBACK VERIFICATION


SELECT
    (SELECT COUNT(*)
     FROM enrollments) AS enrollments_cnt,

    (SELECT COUNT(*)
     FROM students) AS students_cnt,

    (SELECT max_students
     FROM courses
     WHERE course_id = 115) AS course_115_max,

    (SELECT COUNT(*)
     FROM enrollment_audit) AS audit_cnt

FROM dual;


-- ADDITIONAL G18 CHECKS
-- Verify that the temporary G2 student and G5 enrollment
-- were removed by ROLLBACK.

SELECT COUNT(*) AS temporary_student_count
FROM students
WHERE email = 'jane.doe@email.com';

SELECT COUNT(*) AS temporary_enrollment_count
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103;

-- ============================================================
-- END OF FILE: 06_go_live_test.sql
-- ============================================================
