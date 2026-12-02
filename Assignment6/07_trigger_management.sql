
-- =========================================================
-- ASSIGNMENT 6: TRIGGER MANAGEMENT
-- Section 5.2
-- Step 1: List all database triggers
-- =========================================================
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- =========================================================
-- Step 2: Temporarily disable the enrollment audit trigger
-- =========================================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

-- Verify that the trigger is disabled
SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- =========================================================
-- Step 3: Test UPDATE while the audit trigger is disabled
-- =========================================================

-- Check the current audit count for enrollment 1
SELECT COUNT(*) AS audit_before
FROM enrollment_audit
WHERE enrollment_id = 1;

-- Update enrollment 1
UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

-- Check the audit count again
SELECT COUNT(*) AS audit_after
FROM enrollment_audit
WHERE enrollment_id = 1;

-- Roll back the UPDATE
ROLLBACK;

-- =========================================================
-- Step 4: Re-enable the enrollment audit trigger
-- =========================================================

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- Verify that the trigger is enabled
SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- =========================================================
-- Step 5: Verify trigger and package validity
-- =========================================================

-- Check all triggers
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type = 'TRIGGER'
ORDER BY object_name;

-- Check the trigger support package
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;


-- =========================================================
-- Step 6: Repeat Phase 0 Baseline Verification
-- =========================================================

-- 6.1 Check for grade mismatches

SELECT
    enrollment_id,
    score,
    grade AS recorded_grade,
    CASE
        WHEN score >= 90 THEN 'A'
        WHEN score >= 80 THEN 'B'
        WHEN score >= 70 THEN 'C'
        WHEN score >= 60 THEN 'D'
        WHEN score IS NOT NULL THEN 'F'
        ELSE NULL
    END AS expected_grade
FROM enrollments
WHERE NVL(grade, '~') <>
      NVL(
          CASE
              WHEN score >= 90 THEN 'A'
              WHEN score >= 80 THEN 'B'
              WHEN score >= 70 THEN 'C'
              WHEN score >= 60 THEN 'D'
              WHEN score IS NOT NULL THEN 'F'
              ELSE NULL
          END,
          '~'
      );

-- 6.2 Check for course capacity violations

SELECT
    c.course_id,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

-- 6.3 Check student data formatting

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR (email IS NOT NULL AND email <> LOWER(TRIM(email)));

-- =========================================================
-- 5.2  Baseline verification complete
-- =========================================================
   SELECT
    t.trigger_name,
    t.status AS trigger_status,
    o.status AS validity_status
FROM user_triggers t
JOIN user_objects o
    ON o.object_name = t.trigger_name
   AND o.object_type = 'TRIGGER'
ORDER BY t.trigger_name;

-- =========================================================
-- Final Trigger Status and Validity Check.
-- =========================================================
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;