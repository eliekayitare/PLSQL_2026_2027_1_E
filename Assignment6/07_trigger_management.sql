-- ============================================================================
-- SCRIPT  : 07_trigger_management.sql
-- PURPOSE : Phase 5.2 - DBA Trigger Management, Disable/Enable Audit Proof,
--           Object Validity Verification, and Phase 0 Baseline Re-check.
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 1. List all triggers from USER_TRIGGERS with table, type, event, and status
-- ----------------------------------------------------------------------------
SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- ----------------------------------------------------------------------------
-- 2. Disable trg_enrollments_audit, run dummy UPDATE on enrollment_id = 1,
--    verify with SQL that no audit row was written, rollback, and re-enable
-- ----------------------------------------------------------------------------
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
   SET score = score
 WHERE enrollment_id = 1;

-- Prove with SQL that no audit row was written while the trigger is disabled
SELECT COUNT(*) AS audit_rows_while_disabled
  FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- ----------------------------------------------------------------------------
-- 3. Verify that every trigger and package is VALID and ENABLED
-- ----------------------------------------------------------------------------
SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
 ORDER BY object_type, object_name;

SELECT trigger_name,
       table_name,
       status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- ----------------------------------------------------------------------------
-- 4. Re-run the three Phase 0 baseline queries to confirm clean final state
-- ----------------------------------------------------------------------------
-- Baseline Query 1: Row counts across STUDENTS, COURSES, ENROLLMENTS, ENROLLMENT_AUDIT
SELECT 'STUDENTS'         AS table_name, COUNT(*) AS row_count FROM students
UNION ALL
SELECT 'COURSES'          AS table_name, COUNT(*) AS row_count FROM courses
UNION ALL
SELECT 'ENROLLMENTS'      AS table_name, COUNT(*) AS row_count FROM enrollments
UNION ALL
SELECT 'ENROLLMENT_AUDIT' AS table_name, COUNT(*) AS row_count FROM enrollment_audit;

-- Baseline Query 2: Active enrollment counts per course vs. max_students
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id) AS seats_left
  FROM courses c
  LEFT JOIN enrollments e
         ON c.course_id = e.course_id
        AND e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
 ORDER BY c.course_id;

-- Baseline Query 3: Grade-mismatch check across scored enrollments
SELECT e.enrollment_id,
       e.student_id,
       e.course_id,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END AS expected_grade
  FROM enrollments e
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, 'X') <> CASE
                                WHEN e.score >= 90 THEN 'A'
                                WHEN e.score >= 80 THEN 'B'
                                WHEN e.score >= 70 THEN 'C'
                                WHEN e.score >= 60 THEN 'D'
                                ELSE 'F'
                            END
 ORDER BY e.enrollment_id;