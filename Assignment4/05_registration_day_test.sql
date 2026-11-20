-- ############################################################
-- INSY 8311 - Assignment 4: The AUCA Registrar Module
-- Phase 4: Registration Day Integration Test
--                                     (05_registration_day_test.sql)
-- Author : Obay Eljinaid Benoof Abbas | ID: 28801
-- Run AFTER 01, 02, 03 and 04.
-- Everything runs in ONE transaction and ends with ROLLBACK,
-- so the script can be run again and again with the same results.
-- ############################################################

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

-- ============================================================
-- Steps 1 to 5 in one anonymous block
-- ============================================================
DECLARE
    v_message       VARCHAR2(200);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       students.gpa%TYPE;
    v_new_gpa       students.gpa%TYPE;
BEGIN
    -- ---------- Step 1: test conditions ----------
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE courses
       SET max_students = 3
     WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('STEP 1 - Test conditions set: student 1049 Suspended, '
                         || 'course 115 max_students = 3');
    DBMS_OUTPUT.PUT_LINE(' ');

    -- ---------- Step 2: the seven enrollment requests ----------
    DBMS_OUTPUT.PUT_LINE('STEP 2 - Enrollment requests');
    FOR r_req IN (SELECT 'T1' AS test_no, 1010 AS student_id, 103 AS course_id FROM dual
                  UNION ALL SELECT 'T2', 1001, 101 FROM dual
                  UNION ALL SELECT 'T3', 1016, 110 FROM dual
                  UNION ALL SELECT 'T4', 1049, 104 FROM dual
                  UNION ALL SELECT 'T5', 1020, 115 FROM dual
                  UNION ALL SELECT 'T6', 9999, 101 FROM dual
                  UNION ALL SELECT 'T7', 1030, 999 FROM dual
                  ORDER BY 1)
    LOOP
        pr_enroll_student(r_req.student_id, r_req.course_id, v_message);
        DBMS_OUTPUT.PUT_LINE(r_req.test_no || '  Enroll ' || r_req.student_id
                             || ' in ' || r_req.course_id || ' : ' || v_message);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(' ');

    -- ---------- Step 3: scores ----------
    DBMS_OUTPUT.PUT_LINE('STEP 3 - Scores');

    -- the new enrollment of 1010 in 103: its ID is looked up, not typed
    BEGIN
        SELECT enrollment_id
          INTO v_enrollment_id
          FROM enrollments
         WHERE student_id = 1010
           AND course_id  = 103;

        pr_record_score(v_enrollment_id, 87.3, v_message);
        DBMS_OUTPUT.PUT_LINE('T8  Score 87.3 for 1010 in 103 (enrollment '
                             || v_enrollment_id || ') : ' || v_message);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('T8  Enrollment of 1010 in 103 was not found');
    END;

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9  Score 91.2 for enrollment 3    : ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('T10 Score 105 for enrollment 5     : ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11 Score 80 for enrollment 9999   : ' || v_message);
    DBMS_OUTPUT.PUT_LINE(' ');

    -- ---------- Step 4: GPA ----------
    DBMS_OUTPUT.PUT_LINE('STEP 4 - GPA recalculation');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12 GPA of 1001 (' || fn_student_name(1001) || ') : '
                         || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> '
                         || TO_CHAR(v_new_gpa, 'FM0.00'));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13 GPA of 1010 (' || fn_student_name(1010) || ') : '
                         || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> '
                         || TO_CHAR(v_new_gpa, 'FM0.00'));
    DBMS_OUTPUT.PUT_LINE(' ');

    -- ---------- Step 5: report ----------
    DBMS_OUTPUT.PUT_LINE('STEP 5 - Course report');
    pr_course_report('Computer Science');
END;
/

-- ============================================================
-- Step 6: verification with SQL (still inside the transaction)
-- ============================================================

-- T14: log rows per action for this run
SELECT action, COUNT(*) AS log_rows
  FROM registrar_log
 GROUP BY action
 ORDER BY action;

-- the log itself
SELECT log_id, action, student_id, course_id, details, logged_by
  FROM registrar_log
 ORDER BY log_id;

-- all functions and procedures of the module must be VALID
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                       'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                       'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
 ORDER BY object_type, object_name;

-- ============================================================
-- Step 7: clean up
-- ============================================================
ROLLBACK;

-- T15: back to 75 enrollments, no test rows in the log
SELECT (SELECT COUNT(*) FROM enrollments)   AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows
  FROM dual;

-- the test conditions of Step 1 are undone as well
SELECT (SELECT status       FROM students WHERE student_id = 1049) AS status_1049,
       (SELECT max_students FROM courses  WHERE course_id  = 115)  AS max_students_115,
       (SELECT gpa          FROM students WHERE student_id = 1001) AS gpa_1001,
       (SELECT gpa          FROM students WHERE student_id = 1010) AS gpa_1010
  FROM dual;