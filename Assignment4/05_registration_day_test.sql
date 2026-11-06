-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 : The AUCA Registrar Module
-- Script      : 05_registration_day_test.sql  (Phase 4)
-- Author      : Keza Uluat Kendra | ID: 29083
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

VARIABLE g_start_log NUMBER

DECLARE
    v_msg        VARCHAR2(400);
    v_enr_id     enrollments.enrollment_id%TYPE;
    v_old_gpa    students.gpa%TYPE;
    v_new_gpa    students.gpa%TYPE;
BEGIN
    SELECT NVL(MAX(log_id), 0) INTO :g_start_log FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('========== STEP 1: Test conditions ==========');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended (' || SQL%ROWCOUNT || ' row)');
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3 (' || SQL%ROWCOUNT || ' row)');

    DBMS_OUTPUT.PUT_LINE('========== STEP 2: Enrollment requests ==========');
    FOR r IN (SELECT 'T1' AS test_no, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
              SELECT 'T2', 1001, 101 FROM dual UNION ALL
              SELECT 'T3', 1016, 110 FROM dual UNION ALL
              SELECT 'T4', 1049, 104 FROM dual UNION ALL
              SELECT 'T5', 1020, 115 FROM dual UNION ALL
              SELECT 'T6', 9999, 101 FROM dual UNION ALL
              SELECT 'T7', 1030, 999 FROM dual
              ORDER BY 1)
    LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(r.test_no || '  Enroll ' || r.student_id || ' in '
                             || r.course_id || ' -> ' || v_msg);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========== STEP 3: Scores ==========');
    SELECT enrollment_id
    INTO   v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8   Score 87.3 for enrollment ' || v_enr_id || ' -> ' || v_msg);
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9   Score 91.2 for enrollment 3 -> ' || v_msg);
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10  Score 105 for enrollment 5 -> ' || v_msg);
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11  Score 80 for enrollment 9999 -> ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('========== STEP 4: GPA ==========');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12  Student 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13  Student 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    DBMS_OUTPUT.PUT_LINE('========== STEP 5: Report ==========');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('========== STEP 6: Verification ==========');
    DBMS_OUTPUT.PUT_LINE('T14  Log rows for this run:');
    FOR r IN (SELECT action, COUNT(*) AS cnt
              FROM   registrar_log
              WHERE  log_id > :g_start_log
              GROUP BY action
              ORDER BY action)
    LOOP
        DBMS_OUTPUT.PUT_LINE('     ' || RPAD(r.action, 16) || r.cnt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Module objects in USER_OBJECTS:');
    FOR r IN (SELECT object_name, object_type, status
              FROM   user_objects
              WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
              AND    (object_name LIKE 'FN\_%' ESCAPE '\'
                      OR object_name LIKE 'PR\_%' ESCAPE '\')
              ORDER BY object_type, object_name)
    LOOP
        DBMS_OUTPUT.PUT_LINE('     ' || RPAD(r.object_type, 10)
                             || RPAD(r.object_name, 26) || r.status);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========== STEP 7: Clean up ==========');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('ROLLBACK done.');
END;
/

-- ---------------------------------------------------------------------
-- Step 7 verification (T15)
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS enrollment_rows
FROM   enrollments;

SELECT COUNT(*) AS test_log_rows
FROM   registrar_log
WHERE  log_id > :g_start_log;

SELECT student_id, status, gpa
FROM   students
WHERE  student_id IN (1001, 1010, 1049);

SELECT course_id, max_students
FROM   courses
WHERE  course_id = 115;
