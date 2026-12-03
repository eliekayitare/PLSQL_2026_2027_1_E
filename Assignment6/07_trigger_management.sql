-- ============================================================================
-- File   : 07_trigger_management.sql
-- Phase  : 5.2 - Trigger Management
-- Author : Hirwa Imanzi Kelly | ID: 29567
-- ============================================================================

-- 1. List all triggers with table, type, event, and status
SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- 2. Disable trg_enrollments_audit, run an update, verify 0 audit rows, rollback, re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
   SET score = score
 WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
  FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Confirm every trigger and package is VALID and ENABLED
SELECT object_type,
       object_name,
       status
  FROM user_objects
 WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
   AND (object_name LIKE 'TRG_%' OR object_name IN ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG'))
 ORDER BY object_type, object_name;

SELECT trigger_name,
       status
  FROM user_triggers
 ORDER BY trigger_name;

-- 4. Re-run the three Phase 0 baseline queries
-- Baseline 1: Grade mismatches
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
           WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
           WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
           WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
           ELSE 'F'
       END AS correct_grade
  FROM enrollments e
  JOIN students    s ON s.student_id = e.student_id
  JOIN courses     c ON c.course_id  = e.course_id
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, 'NONE') != CASE
                                   WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
                                   WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
                                   WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
                                   WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
                                   ELSE 'F'
                               END
 ORDER BY e.enrollment_id;

-- Baseline 2: Capacity check
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
  FROM courses     c
  JOIN enrollments e ON e.course_id = c.course_id
 WHERE e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
 ORDER BY c.course_code;

-- Baseline 3: Formatting check
SELECT student_id,
       first_name,
       last_name,
       email,
       status
  FROM students
 WHERE email      != LOWER(TRIM(email))
    OR first_name != INITCAP(TRIM(first_name))
    OR last_name  != INITCAP(TRIM(last_name))
 ORDER BY student_id;
