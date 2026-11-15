SET SERVEROUTPUT ON
VARIABLE v_start NUMBER

-- Score of enrollment 5 BEFORE the test (to prove T10 leaves it unchanged)
SELECT enrollment_id, score, grade FROM enrollments WHERE enrollment_id = 5;

-- Steps 1-2: test conditions and the seven enrollment requests (T1-T7)
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    SELECT NVL(MAX(log_id), 0) INTO :v_start FROM registrar_log;   -- remember where this run's log rows start

    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;   -- Step 1: test conditions
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

    FOR r IN (SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL   -- Step 2: the seven requests
              SELECT 1001, 101 FROM dual UNION ALL
              SELECT 1016, 110 FROM dual UNION ALL
              SELECT 1049, 104 FROM dual UNION ALL
              SELECT 1020, 115 FROM dual UNION ALL
              SELECT 9999, 101 FROM dual UNION ALL
              SELECT 1030, 999 FROM dual)
    LOOP
        pr_enroll_student(r.sid, r.cid, v_msg);
        DBMS_OUTPUT.PUT_LINE('Enroll ' || r.sid || ' in ' || r.cid || ' -> ' || v_msg);
    END LOOP;
END;
/

-- Step 3: scores (T8-T11)
DECLARE
    v_msg    VARCHAR2(200);
    v_enr_id enrollments.enrollment_id%TYPE;
BEGIN
    SELECT enrollment_id INTO v_enr_id             -- find the new enrollment with SQL, not typed
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('1010 in 103, 87.3 -> ' || v_msg);
    pr_record_score(3,        91.2, v_msg);  DBMS_OUTPUT.PUT_LINE('Enrollment 3, 91.2 -> ' || v_msg);
    pr_record_score(5,        105,  v_msg);  DBMS_OUTPUT.PUT_LINE('Enrollment 5, 105  -> ' || v_msg);
    pr_record_score(9999,     80,   v_msg);  DBMS_OUTPUT.PUT_LINE('Enrollment 9999, 80 -> ' || v_msg);
END;
/

-- Score of enrollment 5 AFTER the rejected 105 (must be the same as before)
SELECT enrollment_id, score, grade FROM enrollments WHERE enrollment_id = 5;

-- Step 4: GPA (T12-T13)
DECLARE
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1001: ' || v_old || ' -> ' || v_new);
    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1010: ' || v_old || ' -> ' || v_new);
END;
/

-- Step 5: report for Computer Science
BEGIN pr_course_report('Computer Science'); END;
/

-- Step 6: verification (T14 and the VALID check)
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :v_start                           -- only this run's rows
GROUP  BY action
ORDER  BY action;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

-- Step 7: clean up (T15)
ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;                    -- expect 75
SELECT COUNT(*) AS test_log_rows FROM registrar_log WHERE log_id > :v_start;       -- expect 0