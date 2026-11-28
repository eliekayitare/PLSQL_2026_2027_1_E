-- ============================================================================
--  07_trigger_management.sql
-- Purpose: Phase 5.2 DBA trigger management, verification, and baseline re-check
-- Author : [iranzi fidele] | ID: [29604]
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- 1. List all project triggers from USER_TRIGGERS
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

-- 2. Disable trg_enrollments_audit, run UPDATE on enrollment_id = 1,
--    confirm no audit row was written, ROLLBACK, and re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
   SET score = score
 WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
  FROM enrollment_audit
 WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Confirm every trigger is ENABLED and every trigger/package is VALID
SELECT trigger_name,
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
 WHERE (object_type = 'TRIGGER'
        AND object_name IN (
            'TRG_STUDENTS_VALIDATE',
            'TRG_ENROLLMENTS_BEFORE_INSERT',
            'TRG_ENROLLMENTS_SCORE',
            'TRG_COURSES_PROTECT',
            'TRG_ENROLLMENTS_AUDIT',
            'TRG_STUDENTS_STATUS_CASCADE',
            'TRG_ENROLLMENTS_CAPACITY',
            'TRG_ENROLLMENTS_MAINTENANCE'
        ))
    OR (object_type IN ('PACKAGE', 'PACKAGE BODY')
        AND object_name IN ('TRG_SUPPORT_PKG', 'REG_UTIL_PKG', 'REPORT_PKG'))
 ORDER BY object_type, object_name;

-- 4. Re-run the three Phase 0 baseline queries
-- 4a. Grade mismatches
SELECT e.enrollment_id,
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
   AND NVL(e.grade, 'X') <> NVL(
       CASE
           WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
           WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
           WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
           WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
           ELSE 'F'
       END, 'X'
   );

-- 4b. Capacity check
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
  FROM courses c
  JOIN enrollments e
    ON e.course_id = c.course_id
   AND e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

-- 4c. Formatting check
SELECT student_id,
       first_name,
       last_name,
       email,
       status
  FROM students
 WHERE email <> LOWER(email)
    OR first_name <> INITCAP(TRIM(first_name))
    OR last_name <> INITCAP(TRIM(last_name));