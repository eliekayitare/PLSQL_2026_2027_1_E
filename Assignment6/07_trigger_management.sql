SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- Script : 07_trigger_management.sql
-- Phase  : 5 - Trigger Management & Post-Test Baseline Verification
-- Schema : lecturer (XEPDB1)
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================

-- 5.2.1. List project triggers from USER_TRIGGERS
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
WHERE trigger_name IN (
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

-- 5.2.2. Disable trg_enrollments_audit, test UPDATE on enrollment_id = 1, verify 0 audit rows, ROLLBACK, and re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 5.2.3. Verify all triggers and packages are VALID and ENABLED
SELECT
    t.trigger_name,
    t.table_name,
    t.trigger_type,
    t.triggering_event,
    t.status AS trigger_status,
    o.status AS object_status
FROM user_triggers t
JOIN user_objects o
  ON o.object_name = t.trigger_name
 AND o.object_type = 'TRIGGER'
WHERE t.trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY t.trigger_name;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type = 'PACKAGE'
  AND object_name IN ('TRG_SUPPORT_PKG', 'REG_UTIL_PKG', 'REPORT_PKG', 'REGISTRAR_PKG')
ORDER BY object_name;

-- 5.2.4. Re-run Phase 0 baseline queries
-- Baseline Query 1: Grade mismatches
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score IS NULL THEN NULL
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '##') <> CASE
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;

-- Baseline Query 2: Capacity check (Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- Baseline Query 3: Formatting check (name case or email case)
SELECT
    student_id,
    first_name,
    INITCAP(first_name) AS expected_first_name,
    last_name,
    INITCAP(last_name) AS expected_last_name,
    email,
    LOWER(email) AS expected_email,
    status
FROM students
WHERE first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
   OR email      <> LOWER(email)
ORDER BY student_id;