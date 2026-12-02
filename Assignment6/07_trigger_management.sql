-- ===========================================
-- SCRIPT  : 07_trigger_management.sql
-- Purpose : Phase 5.2 trigger management for the DBA:
--           list triggers, disable / enable the audit
--           trigger, check status, re-run the baseline
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 160;

-- 1. All triggers
SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- 2. Disable the audit trigger and show that no audit row is written
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
  FROM user_triggers
 WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

SELECT COUNT(*) AS audit_rows_before
  FROM enrollment_audit
 WHERE enrollment_id = 1;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_after
  FROM enrollment_audit
 WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Every trigger and the package VALID and ENABLED
SELECT o.object_name,
       o.object_type,
       o.status        AS valid_status,
       t.status        AS enabled_status
  FROM user_objects o
  LEFT JOIN user_triggers t
    ON t.trigger_name = o.object_name
 WHERE o.object_type = 'TRIGGER'
    OR o.object_name = 'TRG_SUPPORT_PKG'
 ORDER BY o.object_type, o.object_name;

-- 4. Phase 0 baseline queries again
SELECT enrollment_id,
       student_name,
       course_code,
       score,
       stored_grade,
       correct_grade
  FROM (SELECT e.enrollment_id,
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
         WHERE e.score IS NOT NULL)
 WHERE stored_grade IS NULL
    OR stored_grade <> correct_grade
 ORDER BY enrollment_id;

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
  FROM courses c
  JOIN enrollments e
    ON e.course_id = c.course_id
   AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
 ORDER BY c.course_id;

SELECT student_id,
       '[' || first_name || ']' AS first_name,
       '[' || last_name  || ']' AS last_name,
       email,
       CASE WHEN email      <> LOWER(email)              THEN 'EMAIL '      END ||
       CASE WHEN first_name <> INITCAP(TRIM(first_name)) THEN 'FIRST_NAME ' END ||
       CASE WHEN last_name  <> INITCAP(TRIM(last_name))  THEN 'LAST_NAME'   END AS problem
  FROM students
 WHERE email      <> LOWER(email)
    OR first_name <> INITCAP(TRIM(first_name))
    OR last_name  <> INITCAP(TRIM(last_name))
 ORDER BY student_id;
