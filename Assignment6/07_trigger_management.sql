-- ============================================================================
-- File:   07_trigger_management.sql
-- Phase:  Phase 5.2 - Trigger Management & Final Baseline Verification
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Dukuze Hubert Tobi  ID: 29673
-- ============================================================================

SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;

-- ----------------------------------------------------------------------------
-- 1. List all triggers in the schema
-- ----------------------------------------------------------------------------
SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- ----------------------------------------------------------------------------
-- 2. Disable trg_enrollments_audit, run UPDATE, verify 0 audit rows, ROLLBACK,
--    and re-enable the trigger
-- ----------------------------------------------------------------------------
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
   SET score = score
 WHERE enrollment_id = 1;

-- Verify no audit row was written while the trigger was disabled
SELECT COUNT(*) AS audit_rows_while_disabled
  FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- ----------------------------------------------------------------------------
-- 3. Verify every trigger is ENABLED and every trigger/package is VALID
-- ----------------------------------------------------------------------------
SELECT trigger_name,
       table_name,
       status AS trigger_status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

SELECT object_name,
       object_type,
       status AS compile_status
  FROM user_objects
 WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
   AND object_name IN (
       'TRG_STUDENTS_VALIDATE',
       'TRG_ENROLLMENTS_BEFORE_INSERT',
       'TRG_ENROLLMENTS_SCORE',
       'TRG_COURSES_PROTECT',
       'TRG_ENROLLMENTS_AUDIT',
       'TRG_STUDENTS_STATUS_CASCADE',
       'TRG_ENROLLMENTS_CAPACITY',
       'TRG_ENROLLMENTS_MAINTENANCE',
       'TRG_SUPPORT_PKG',
       'REG_UTIL_PKG',
       'REPORT_PKG'
   )
 ORDER BY object_type, object_name;

-- ----------------------------------------------------------------------------
-- 4. Re-run the three Phase 0 baseline queries
-- ----------------------------------------------------------------------------

-- Baseline Query 1: Grade Mismatches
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
  JOIN students s ON e.student_id = s.student_id
  JOIN courses  c ON e.course_id  = c.course_id
 WHERE e.score IS NOT NULL
   AND (
       e.grade IS NULL
       OR e.grade <> CASE
                         WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
                         WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
                         WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
                         WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
                         ELSE 'F'
                     END
   )
 ORDER BY e.enrollment_id;

-- Baseline Query 2: Capacity Check
SELECT c.course_id,
       c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
  FROM courses c
  JOIN enrollments e ON c.course_id = e.course_id
 WHERE e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
 ORDER BY c.course_id;

-- Baseline Query 3: Formatting Check
SELECT student_id,
       first_name,
       last_name,
       email
  FROM students
 WHERE email <> LOWER(email)
    OR first_name <> INITCAP(TRIM(first_name))
    OR last_name <> INITCAP(TRIM(last_name))
 ORDER BY student_id;