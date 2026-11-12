SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 4: Registration Day integration test
-- Purpose : simulates a busy registration day in ONE transaction and ends with ROLLBACK
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
v_msg  VARCHAR2(200);
v_eid enrollments.enrollment_id%TYPE;
v_old students.gpa%TYPE;
v_new students.gpa%TYPE;
v_start DATE := SYSDATE;   -- marks the start of this run, used to count its log rows
v_enroll_before  NUMBER;
v_enroll_after NUMBER;
v_log_after NUMBER;
 v_invalid NUMBER;
BEGIN
SELECT COUNT(*) INTO v_enroll_before FROM enrollments;
DBMS_OUTPUT.PUT_LINE('Enrollments before the test: ' || v_enroll_before);
DBMS_OUTPUT.PUT_LINE('--- Step 1: test conditions ---');
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id = 115;
DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');
FOR r IN (SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual
UNION ALL SELECT 'T2', 1001, 101 FROM dual
UNION ALL SELECT 'T3', 1016, 110 FROM dual
UNION ALL SELECT 'T4', 1049, 104 FROM dual
UNION ALL SELECT 'T5', 1020, 115 FROM dual
UNION ALL SELECT 'T6', 9999, 101 FROM dual
UNION ALL SELECT 'T7', 1030, 999 FROM dual)
LOOP
pr_enroll_student(r.student_id, r.course_id, v_msg);
DBMS_OUTPUT.PUT_LINE(r.test_id || ': ' || v_msg);
END LOOP;

DBMS_OUTPUT.PUT_LINE('--- Step 3: scores ---');
SELECT MAX(enrollment_id) INTO v_eid
FROM  enrollments
WHERE  student_id = 1010 AND course_id = 103;

pr_record_score(v_eid, 87.3, v_msg);   DBMS_OUTPUT.PUT_LINE('T8 : ' || v_msg);
pr_record_score(3,     91.2, v_msg);   DBMS_OUTPUT.PUT_LINE('T9 : ' || v_msg);
pr_record_score(5,    105,   v_msg);   DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);
pr_record_score(9999,  80,   v_msg);   DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA ---');
FOR r IN (SELECT 1001 AS student_id FROM dual UNION ALL SELECT 1010 FROM dual)
LOOP
 pr_recalculate_gpa(r.student_id, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('GPA of ' || r.student_id || ': ' || TO_CHAR(v_old, 'FM0.00')
|| ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END LOOP;

DBMS_OUTPUT.PUT_LINE('--- Step 5: report ---');
pr_course_report('Computer Science');

DBMS_OUTPUT.PUT_LINE('--- Step 6: verification ---');
FOR r IN (SELECT action, COUNT(*) AS cnt FROM   registrar_log WHERE  logged_at >= v_start
GROUP  BY action
ORDER  BY action)
LOOP
DBMS_OUTPUT.PUT_LINE('Log rows ' || r.action || ': ' || r.cnt);
END LOOP;
FOR r IN (SELECT object_type, object_name, status FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND  (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER  BY object_type, object_name)
LOOP
DBMS_OUTPUT.PUT_LINE(r.object_type || ' ' || r.object_name || ': ' || r.status);
END LOOP;

SELECT COUNT(*) INTO v_invalid
FROM user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
AND status <> 'VALID';
DBMS_OUTPUT.PUT_LINE('Invalid objects: ' || v_invalid);

 ROLLBACK;
DBMS_OUTPUT.PUT_LINE('--- Step 7: after ROLLBACK ---');

SELECT COUNT(*) INTO v_enroll_after FROM enrollments;
SELECT COUNT(*) INTO v_log_after    FROM registrar_log WHERE logged_at >= v_start;
DBMS_OUTPUT.PUT_LINE('Enrollments after ROLLBACK: ' || v_enroll_after || ' (before: ' || v_enroll_before || ')');
DBMS_OUTPUT.PUT_LINE('Log rows from this test after ROLLBACK: ' || v_log_after);
END;
/
