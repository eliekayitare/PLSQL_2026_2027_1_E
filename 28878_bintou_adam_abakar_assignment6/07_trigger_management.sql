-- ============================================================================
-- Assignment 6 - Phase 5.2: Trigger Management and Post-Test Baseline
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

SET SERVEROUTPUT ON
SET LINESIZE 180
SET PAGESIZE 100

-- 1. List all triggers from USER_TRIGGERS
SELECT trigger_name,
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
 ORDER BY trigger_name;

-- 2. Disable trg_enrollments_audit, run test update, verify no audit row, rollback, re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
   SET score = score
 WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
  FROM enrollment_audit
 WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Verify all triggers and packages are VALID and ENABLED
SELECT trigger_name,
       table_name,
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
 ORDER BY trigger_name;

SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_UTIL_PKG')
 ORDER BY object_name, object_type;

-- 4. Re-run the three Phase 0 baseline queries
-- Query 1: Grade mismatches
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score IS NULL THEN NULL
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS expected_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;

-- Query 2: Capacity check
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- Query 3: Formatting check on STUDENTS
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
ORDER BY student_id;