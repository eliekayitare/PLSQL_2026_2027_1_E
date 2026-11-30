-- ===========================================
-- File    : 07_trigger_management.sql
-- Purpose : DBA inspection, disable/enable test,
--           and final validity verification.
-- Author  : [SHEMA CEDRIC] | ID: [29545]
-- ===========================================

SET SERVEROUTPUT ON;

-- Run only after 06_go_live_test.sql has completed.
-- ALTER TRIGGER is DDL and causes implicit commits in Oracle.
-- Ensure no unrelated uncommitted work exists in this session.

-- 1. List all triggers with table, type, event and status.
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- 2. Record the audit row count for enrollment 1 before the test.
SELECT COUNT(*) AS audit_rows_before
FROM enrollment_audit
WHERE enrollment_id = 1;

-- Make sure no pending DML is committed by the following DDL.
ROLLBACK;

-- Disable the audit trigger.
ALTER TRIGGER trg_enrollments_audit DISABLE;

-- Confirm that the trigger is disabled.
SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- Direct SQL UPDATE while the audit trigger is disabled.
UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

-- The audit count should be unchanged from AUDIT_ROWS_BEFORE.
SELECT COUNT(*) AS audit_rows_while_disabled
FROM enrollment_audit
WHERE enrollment_id = 1;

-- Undo the test UPDATE.
ROLLBACK;

-- Re-enable the audit trigger immediately.
ALTER TRIGGER trg_enrollments_audit ENABLE;

-- Confirm that the trigger is enabled again.
SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- Final audit count should still equal the original count.
SELECT COUNT(*) AS audit_rows_after_test
FROM enrollment_audit
WHERE enrollment_id = 1;

-- 3. List all triggers. All project triggers should be ENABLED.
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY trigger_name;

-- Expected: no rows.
SELECT trigger_name, table_name, status
FROM user_triggers
WHERE status <> 'ENABLED'
ORDER BY trigger_name;

-- 4. Verify project packages and package bodies are VALID.
-- Packages do not have ENABLED/DISABLED status; triggers do.
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'TRG_SUPPORT_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;

-- Expected: no rows.
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'TRG_SUPPORT_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
  AND status <> 'VALID'
ORDER BY object_name, object_type;

-- 5. Re-run the three Phase 0 baseline queries.
-- Each query should return zero rows.

-- BASELINE QUERY 1: Grade mismatches.
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        WHEN e.score IS NOT NULL THEN 'F'
        ELSE NULL
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
  AND (
      e.score IS NULL
      OR e.grade <>
          CASE
              WHEN e.score >= 90 THEN 'A'
              WHEN e.score >= 80 THEN 'B'
              WHEN e.score >= 70 THEN 'C'
              WHEN e.score >= 60 THEN 'D'
              WHEN e.score IS NOT NULL THEN 'F'
              ELSE NULL
          END
  )
ORDER BY e.enrollment_id;

-- BASELINE QUERY 2: Courses exceeding capacity.
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;

-- BASELINE QUERY 3: Incorrectly formatted students.
SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
   OR email <> LOWER(email)
ORDER BY student_id;ECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
   OR email <> LOWER(email)
ORDER BY student_id;
-- ============================================================
-- END OF PHASE 6
-- ============================================================