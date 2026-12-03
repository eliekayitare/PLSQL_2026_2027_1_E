-- ============================================================================
-- SCRIPT  : 07_trigger_management.sql
-- PURPOSE : Phase 5.2 - Trigger Inventory, Disable/Enable Drill, and Final Baseline
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON
SET PAGESIZE 100
SET LINESIZE 180

-- ----------------------------------------------------------------------------
-- 1. List all project triggers from USER_TRIGGERS
-- ----------------------------------------------------------------------------
SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM   user_triggers
WHERE  trigger_name IN (
           'TRG_STUDENTS_VALIDATE',
           'TRG_ENROLLMENTS_BEFORE_INSERT',
           'TRG_ENROLLMENTS_SCORE',
           'TRG_COURSES_PROTECT',
           'TRG_ENROLLMENTS_AUDIT',
           'TRG_STUDENTS_STATUS_CASCADE',
           'TRG_ENROLLMENTS_CAPACITY',
           'TRG_ENROLLMENTS_MAINTENANCE'
       )
ORDER BY table_name, trigger_name;

-- ----------------------------------------------------------------------------
-- 2. Disable trg_enrollments_audit, run an UPDATE, verify 0 audit rows,
--    roll back, and enable trg_enrollments_audit again
-- ----------------------------------------------------------------------------
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET    score = score
WHERE  enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
FROM   enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- ----------------------------------------------------------------------------
-- 3. Verify every trigger and package is VALID and ENABLED
-- ----------------------------------------------------------------------------
SELECT trigger_name,
       table_name,
       status AS trigger_status
FROM   user_triggers
WHERE  trigger_name IN (
           'TRG_STUDENTS_VALIDATE',
           'TRG_ENROLLMENTS_BEFORE_INSERT',
           'TRG_ENROLLMENTS_SCORE',
           'TRG_COURSES_PROTECT',
           'TRG_ENROLLMENTS_AUDIT',
           'TRG_STUDENTS_STATUS_CASCADE',
           'TRG_ENROLLMENTS_CAPACITY',
           'TRG_ENROLLMENTS_MAINTENANCE'
       )
ORDER BY table_name, trigger_name;

SELECT object_name,
       object_type,
       status
FROM   user_objects
WHERE  object_name IN (
           'TRG_SUPPORT_PKG',
           'REG_CONSTANTS_PKG',
           'REG_UTIL_PKG',
           'REGISTRAR_PKG',
           'REPORT_PKG',
           'TRG_STUDENTS_VALIDATE',
           'TRG_ENROLLMENTS_BEFORE_INSERT',
           'TRG_ENROLLMENTS_SCORE',
           'TRG_COURSES_PROTECT',
           'TRG_ENROLLMENTS_AUDIT',
           'TRG_STUDENTS_STATUS_CASCADE',
           'TRG_ENROLLMENTS_CAPACITY',
           'TRG_ENROLLMENTS_MAINTENANCE'
       )
ORDER BY object_type, object_name;

-- ----------------------------------------------------------------------------
-- 4. Re-run the three Phase 0 baseline queries
-- ----------------------------------------------------------------------------

-- 4.1 Grade mismatches
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN ROUND(e.score / 0.5) * 0.5 >= 90 THEN 'A'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 80 THEN 'B'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 70 THEN 'C'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 60 THEN 'D'
           ELSE 'F'
       END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '?') <> CASE
           WHEN ROUND(e.score / 0.5) * 0.5 >= 90 THEN 'A'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 80 THEN 'B'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 70 THEN 'C'
           WHEN ROUND(e.score / 0.5) * 0.5 >= 60 THEN 'D'
           ELSE 'F'
       END
ORDER BY e.enrollment_id;

-- 4.2 Capacity check
SELECT c.course_id,
       c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status    = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- 4.3 Formatting check
SELECT student_id,
       first_name,
       last_name,
       email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name))
ORDER BY student_id;
