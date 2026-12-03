-- ======================================================================
-- Assignment 6 - Phase 5: Trigger Management 
-- Author: Munyemana Umuhoza Delice Christella | ID: 28208
-- ========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- 1. All my triggers: table, type, event and status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER BY table_name, trigger_name;

-- 2. Switch the audit trigger off 
ALTER TRIGGER trg_enrollments_audit DISABLE;

-- Update one row and check that no audit row appears, then undo it
DECLARE
    v_before NUMBER;
    v_after  NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_before FROM enrollment_audit;

    UPDATE enrollments SET score = score WHERE enrollment_id = 1;

    SELECT COUNT(*) INTO v_after FROM enrollment_audit;
    DBMS_OUTPUT.PUT_LINE('Audit rows before: ' || v_before || ', after: ' || v_after);
    IF v_after = v_before THEN
        DBMS_OUTPUT.PUT_LINE('PASS: no audit row was written while the trigger was disabled');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: an audit row was written');
    END IF;

    ROLLBACK;
END;
/


ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Every trigger must be VALID and ENABLED
SELECT t.trigger_name, o.status AS validity, t.status AS enabled_state
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name
                      AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER BY t.trigger_name;

-- The packages must be VALID too
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_UTIL_PKG')
ORDER BY object_name, object_type;

-- 4. The three Phase 0 baseline queries again
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    (e.grade IS NULL OR e.grade <> CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END);

SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name  <> INITCAP(last_name);