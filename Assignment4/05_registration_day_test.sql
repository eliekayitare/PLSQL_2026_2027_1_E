-- ===========================================
-- Phase 4: Registration Day Integration Test
-- Author : Marwan Essameldin Said | ID: 28860
-- One transaction, ends with ROLLBACK so it can be re-run with the same results.
-- ===========================================
SET SERVEROUTPUT ON;

-- remember the last log_id so Step 6 / Step 7 only look at rows of this run
VARIABLE v_base NUMBER
BEGIN
    SELECT NVL(MAX(log_id), 0) INTO :v_base FROM registrar_log;
END;
/

DECLARE
    v_msg     VARCHAR2(200);
    v_enr_id  enrollments.enrollment_id%TYPE;
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== STEP 1: test conditions ===');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('=== STEP 2: enrollment requests ===');
    FOR r IN (SELECT 'T1' AS test_no, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
              SELECT 'T2', 1001, 101 FROM dual UNION ALL
              SELECT 'T3', 1016, 110 FROM dual UNION ALL
              SELECT 'T4', 1049, 104 FROM dual UNION ALL
              SELECT 'T5', 1020, 115 FROM dual UNION ALL
              SELECT 'T6', 9999, 101 FROM dual UNION ALL
              SELECT 'T7', 1030, 999 FROM dual) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(r.test_no || ' (' || r.student_id || ' in ' || r.course_id || '): ' || v_msg);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('=== STEP 3: scores ===');
    SELECT MAX(enrollment_id) INTO v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    pr_record_score(v_enr_id, 87.3, v_msg); DBMS_OUTPUT.PUT_LINE('T8 : ' || v_msg);
    pr_record_score(3,        91.2, v_msg); DBMS_OUTPUT.PUT_LINE('T9 : ' || v_msg);
    pr_record_score(5,        105,  v_msg); DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);
    pr_record_score(9999,     80,   v_msg); DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('=== STEP 4: GPA ===');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12: student 1001 GPA ' || v_old_gpa || ' -> ' || v_new_gpa);
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13: student 1010 GPA ' || v_old_gpa || ' -> ' || v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('=== STEP 5: report ===');
    pr_course_report('Computer Science');
END;
/

-- STEP 6: verification (T14)
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :v_base
GROUP BY action
ORDER BY action;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND   (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;

-- STEP 7: clean up (T15)
ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS test_rows_in_log           FROM registrar_log WHERE log_id > :v_base;