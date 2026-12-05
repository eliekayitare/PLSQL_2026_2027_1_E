-- ===========================================================
-- Script : 07_trigger_management.sql (Project 6 - Phase 5.2)
-- Purpose: DBA script - list triggers, disable/enable the audit
--          trigger safely, verify status, re-run the baselines
-- Note   : ALTER TRIGGER is DDL (implicit COMMIT), which is why
--          this is kept out of the Go-Live test script.
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name     FORMAT A30
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A26
COLUMN object_name      FORMAT A30
COLUMN object_type      FORMAT A14

PROMPT === 1. All triggers ===
SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

PROMPT === 2. Disable the audit trigger and prove no audit row is written ===
SELECT COUNT(*) AS audit_rows_before FROM enrollment_audit;

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status FROM user_triggers
 WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_after_update FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status FROM user_triggers
 WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT === 3. Every trigger and the package: VALID and ENABLED ===
SELECT o.object_name, o.object_type, o.status AS compiled,
       t.status AS enabled
  FROM user_objects o
  LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
 WHERE o.object_type = 'TRIGGER'
    OR o.object_name = 'TRG_SUPPORT_PKG'
 ORDER BY o.object_type, o.object_name;

COLUMN student_name  FORMAT A20
COLUMN course_code   FORMAT A10
COLUMN stored_grade  FORMAT A6
COLUMN correct_grade FORMAT A7
COLUMN first_name    FORMAT A15
COLUMN last_name     FORMAT A15
COLUMN email         FORMAT A35

PROMPT === 4a. Baseline 1 again: grade mismatches ===
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code, e.score, e.grade AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D'
            ELSE 'F' END AS correct_grade
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, '-') <> CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
                                 WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D'
                                 ELSE 'F' END
 ORDER BY e.enrollment_id;

PROMPT === 4b. Baseline 2 again: over-capacity courses ===
SELECT c.course_code, c.max_students, COUNT(e.enrollment_id) AS active_enrollments
  FROM courses c
  JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

PROMPT === 4c. Baseline 3 again: formatting problems ===
SELECT student_id, first_name, last_name, email
  FROM students
 WHERE email <> LOWER(email)
    OR first_name <> INITCAP(first_name)
    OR last_name  <> INITCAP(last_name);