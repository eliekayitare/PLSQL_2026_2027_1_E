
-- 2. `07_trigger_management.sql` (DBA Trigger Management & Final Verification)

-- =========================================================
-- Script  : 07_trigger_management.sql
-- Purpose : Phase 5.2 - DBA trigger inspection, disable/enable test, and final baseline check
-- Author  : [Charles IRADUKUNDA] | ID: [20252SEN115]
-- =========================================================

SET SERVEROUTPUT ON;

-- 1. List all triggers from USER_TRIGGERS
SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- 2. Disable trg_enrollments_audit, perform an update, verify no audit row is written, rollback, and re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
   SET score = score
 WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
  FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Verify all triggers are ENABLED and all triggers + packages are VALID
SELECT trigger_name, status
  FROM user_triggers
 ORDER BY trigger_name;

SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
 ORDER BY object_type, object_name;

-- 4. Re-run the three Phase 0 baseline queries

-- Baseline Query 1: Grade mismatches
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
  JOIN students s ON e.student_id = s.student_id
  JOIN courses c ON e.course_id = c.course_id
 WHERE e.score IS NOT NULL
   AND (e.grade IS NULL OR e.grade <> CASE 
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
       END);

-- Baseline Query 2: Capacity check
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
  FROM courses c
  JOIN enrollments e ON c.course_id = e.course_id
 WHERE e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

-- Baseline Query 3: Formatting check
SELECT student_id,
       first_name,
       last_name,
       email
  FROM students
 WHERE email <> LOWER(email)
    OR first_name <> INITCAP(first_name)
    OR last_name <> INITCAP(last_name);