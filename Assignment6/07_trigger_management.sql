-- =============================================================
-- Assignment 6 | Phase 5 : Trigger management (for the DBA)
-- Author : [Your Name] | ID: [Your ID]
-- Run after 06_go_live_test.sql (which ends with a ROLLBACK).
-- =============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- 1. All triggers with table, type, event and status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY table_name, trigger_name;

-- 2. Disable the audit trigger and show that no audit row is written
SELECT COUNT(*) AS audit_rows_before
FROM   enrollment_audit WHERE enrollment_id = 1;

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_after
FROM   enrollment_audit WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Every trigger and the package must be VALID and ENABLED
SELECT t.trigger_name, o.status AS object_status, t.status AS trigger_status
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name
                      AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY t.trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER  BY object_type;

-- 4. Phase 0 baseline queries again
-- 4.1 Grade mismatches
SELECT x.enrollment_id,
       x.student_name,
       x.course_code,
       x.score,
       x.stored_grade,
       x.correct_grade
FROM  (SELECT e.enrollment_id,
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
       WHERE  e.score IS NOT NULL) x
WHERE  x.stored_grade IS NULL
   OR  x.stored_grade <> x.correct_grade
ORDER  BY x.enrollment_id;

-- 4.2 Capacity check
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- 4.3 Formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;
