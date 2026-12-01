-- Assignment 6 
=====================================================
--Phase 5.2: Trigger management (DBA script)
-- Author : [kayitesi costah] | ID: [20251SEN112]
=====================================================
SET SERVEROUTPUT ON;
-- 1. All triggers with table, type, event and status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY table_name, trigger_name;

-- 2. Disable the audit trigger, update, prove no audit row, roll back, re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT COUNT(*) AS audit_rows_before FROM enrollment_audit WHERE enrollment_id = 1;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_after FROM enrollment_audit WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Every trigger and package is VALID and ENABLED
SELECT t.trigger_name, t.status AS enabled_status, o.status AS valid_status
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY t.trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_UTIL_PKG')
ORDER  BY object_name, object_type;

-- 4. Phase 0 baseline queries again
SELECT e.enrollment_id, c.course_code, e.score, e.grade AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D' ELSE 'F' END AS correct_grade
FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '~') <> CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
                                 WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D' ELSE 'F' END;

SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c JOIN enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

SELECT student_id, first_name, last_name, email, status
FROM   students
WHERE  first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name))
OR     email      <> LOWER(email)
OR     INSTR(email, '@') < 2
OR     INSTR(email, '.', INSTR(email, '@') + 2) = 0;
