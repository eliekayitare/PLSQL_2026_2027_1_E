-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Phase 5: Trigger management (for the DBA)
-- Author: Jarwin Worquie Monboe | ID: 26233
-- =========================================================
-- ALTER TRIGGER is DDL and commits the current transaction, so this
-- script runs on its own, after the Go-Live test (never inside it).

SET SERVEROUTPUT ON;

-- 1. All triggers: table, type, event, status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER BY table_name, trigger_name;

-- 2. Disable the audit trigger and show that no audit row is written
ALTER TRIGGER trg_enrollments_audit DISABLE;

VARIABLE v_before NUMBER
BEGIN
    SELECT COUNT(*) INTO :v_before FROM enrollment_audit WHERE enrollment_id = 1;
END;
/

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT :v_before AS audit_rows_before,
       (SELECT COUNT(*) FROM enrollment_audit WHERE enrollment_id = 1) AS audit_rows_after
FROM   dual;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Everything VALID and ENABLED
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
AND    (object_name LIKE 'TRG\_%' ESCAPE '\'
        OR object_name IN ('REG_UTIL_PKG', 'REG_CONSTANTS_PKG', 'REGISTRAR_PKG', 'REPORT_PKG'))
ORDER BY object_type, object_name;

SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;

-- 4. The three Phase 0 baseline queries again
SELECT *
FROM (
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
)
WHERE stored_grade IS NULL OR stored_grade <> correct_grade
ORDER BY enrollment_id;

SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER BY student_id;
