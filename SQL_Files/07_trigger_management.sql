-- ===========================================
-- FILE    : 07_trigger_management.sql
-- Purpose : Phase 5.2 - DBA script: list, disable/enable,
--           validity check, baseline queries again
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
-- ALTER TRIGGER is DDL: it COMMITs first. Run this script only
-- after the Go-Live test has finished with its ROLLBACK.

-- ===== CHUNK 1 : display settings (no screenshot) =====
SET SERVEROUTPUT ON
SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name     FORMAT A30
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A26
COLUMN object_name      FORMAT A30
COLUMN object_type      FORMAT A13
COLUMN student          FORMAT A18
COLUMN stored_grade     FORMAT A12
COLUMN correct_grade    FORMAT A13
COLUMN first_name       FORMAT A12
COLUMN last_name        FORMAT A12
COLUMN email            FORMAT A24

-- ===== CHUNK 2 : screenshot p5_mgmt_trigger_list.png =====
-- 1) All my triggers with table, type, event and status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- ===== CHUNK 3 : screenshot p5_mgmt_disable_audit.png =====
-- 2) Disable the audit trigger, change a row, prove nothing was
--    audited, undo, enable again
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

-- ===== CHUNK 4 : screenshot p5_mgmt_valid_enabled.png =====
-- 3) Every trigger VALID and ENABLED, packages VALID
SELECT o.object_name, o.object_type, o.status AS validity,
       t.status AS enabled
FROM   user_objects  o
LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE  o.object_type = 'TRIGGER'
OR     o.object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG',
                         'REG_UTIL_PKG', 'REG_CONSTANTS_PKG')
ORDER  BY o.object_type, o.object_name;

-- ===== CHUNK 5 : screenshot p5_mgmt_baseline_again.png =====
-- 4) The three Phase 0 baseline queries again
-- 4a grade mismatches
SELECT enrollment_id, student, course_code, score,
       stored_grade, correct_grade
FROM  (SELECT e.enrollment_id,
              s.first_name || ' ' || s.last_name AS student,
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
       JOIN   students    s ON s.student_id = e.student_id
       JOIN   courses     c ON c.course_id  = e.course_id
       WHERE  e.score IS NOT NULL)
WHERE  NVL(stored_grade, '-') <> correct_grade
ORDER  BY enrollment_id;

-- 4b capacity check
SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses     c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;

-- 4c formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name  <> INITCAP(last_name)
ORDER  BY student_id;
