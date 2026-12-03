-- ============================================================
-- SCRIPT  : 07_trigger_management.sql
-- Phase   : 5.2 (Trigger management for the DBA)
-- Purpose : 1) list all triggers
--           2) disable trg_enrollments_audit, prove no audit row is
--              written, roll back, enable the trigger again
--           3) show that every trigger and the package are VALID and
--              ENABLED, then run the Phase 0 baseline queries again
-- Note    : ALTER TRIGGER is DDL, so it commits. That is why this
--           script runs AFTER the Go-Live test and never inside it.
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================================
SET SERVEROUTPUT ON
SET AUTOCOMMIT OFF
SHOW AUTOCOMMIT

COLUMN trigger_name     FORMAT A32
COLUMN table_name       FORMAT A14
COLUMN trigger_type     FORMAT A18
COLUMN triggering_event FORMAT A28
COLUMN status           FORMAT A9
COLUMN trigger_status   FORMAT A14
COLUMN object_status    FORMAT A13
COLUMN object_name      FORMAT A20
COLUMN object_type      FORMAT A14

-- ------------------------------------------------------------
-- 1) List all triggers
-- ------------------------------------------------------------
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER BY table_name, trigger_name;

-- ------------------------------------------------------------
-- 2) Disable the audit trigger and prove that no audit row is written
-- ------------------------------------------------------------
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_for_enrollment_1
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- ------------------------------------------------------------
-- 3) Every trigger and the package must be VALID and ENABLED
-- ------------------------------------------------------------
SELECT t.trigger_name,
       t.status AS trigger_status,
       o.status AS object_status
FROM   user_triggers t
JOIN   user_objects  o ON  o.object_name = t.trigger_name
                       AND o.object_type = 'TRIGGER'
ORDER BY t.trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;

SELECT COUNT(*) AS triggers_not_valid_or_enabled
FROM   user_triggers t
JOIN   user_objects  o ON  o.object_name = t.trigger_name
                       AND o.object_type = 'TRIGGER'
WHERE  t.status <> 'ENABLED' OR o.status <> 'VALID';

-- ------------------------------------------------------------
-- 3) Phase 0 baseline queries, run again
-- ------------------------------------------------------------

-- Baseline 1: Grade mismatches (rule R5)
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
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '?') <> CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END
ORDER BY e.enrollment_id;

-- Baseline 2: Capacity check (rule R4)
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_id;

-- Baseline 3: Formatting check (rule R1)
SELECT student_id, first_name, last_name, email
FROM students
WHERE email      <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
ORDER BY student_id;