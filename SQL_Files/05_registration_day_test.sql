-- FILE  registration_day_test.sql
-- Purpose : Phase 4 - Registration Day integration test,
--           one transaction, ends with ROLLBACK (re-runnable)

SET SERVEROUTPUT ON


DECLARE
    v_msg       VARCHAR2(400);
    v_new_id    enrollments.enrollment_id%TYPE;
    v_old       students.gpa%TYPE;
    v_new       students.gpa%TYPE;
    v_log_max   NUMBER;   -- highest log_id before the test
    v_log_rows  NUMBER;   -- log rows before the test
BEGIN
    SELECT NVL(MAX(log_id), 0), COUNT(*) INTO v_log_max, v_log_rows
    FROM   registrar_log;
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG rows before the test: ' || v_log_rows);

    -- ---------- Step 1: test conditions ----------
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

    -- ---------- Step 2: the seven enrollment requests ----------
    DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');
    FOR r IN (SELECT 1 AS seq, 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual
              UNION ALL SELECT 2, 'T2', 1001, 101 FROM dual
              UNION ALL SELECT 3, 'T3', 1016, 110 FROM dual
              UNION ALL SELECT 4, 'T4', 1049, 104 FROM dual
              UNION ALL SELECT 5, 'T5', 1020, 115 FROM dual
              UNION ALL SELECT 6, 'T6', 9999, 101 FROM dual
              UNION ALL SELECT 7, 'T7', 1030, 999 FROM dual
              ORDER BY 1)
    LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(RPAD(r.test_id, 4) || v_msg);
    END LOOP;

    -- ---------- Step 3: scores ----------
    DBMS_OUTPUT.PUT_LINE('--- Step 3: scores ---');
    -- the new enrollment of 1010 in 103, found with SQL
    SELECT enrollment_id INTO v_new_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    pr_record_score(v_new_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8  ' || v_msg);
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9  ' || v_msg);
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10 ' || v_msg);
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11 ' || v_msg);

    -- ---------- Step 4: GPA ----------
    DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA ---');
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('T12 GPA 1001: ' || TO_CHAR(v_old, 'FM0.00')
        || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('T13 GPA 1010: ' || TO_CHAR(v_old, 'FM0.00')
        || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

    -- ---------- Step 5: report ----------
    DBMS_OUTPUT.PUT_LINE('--- Step 5: course report ---');
    pr_course_report('Computer Science');

    -- ---------- Step 6: log rows of this run ----------
    DBMS_OUTPUT.PUT_LINE('--- Step 6: T14 log rows for this run ---');
    FOR r IN (SELECT action, COUNT(*) AS cnt
              FROM   registrar_log
              WHERE  log_id > v_log_max
              GROUP  BY action
              ORDER  BY action)
    LOOP
        DBMS_OUTPUT.PUT_LINE(RPAD(r.action, 18) || r.cnt);
    END LOOP;
END;
/

-- Step 6 (continued): all functions and procedures VALID
COLUMN object_name FORMAT A24
COLUMN object_type FORMAT A12
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

-- ---------- Step 7: clean up and prove it ----------
ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments)    AS enrollments,
       (SELECT COUNT(*) FROM registrar_log)  AS log_rows_now
FROM   dual;
