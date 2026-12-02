-- =====================================================================
-- INSY 8311 - Assignment 6 - Phase 5.2
-- Script  : 07_trigger_management.sql   
-- Purpose : list, disable / enable and check the triggers, then repeat
--           the Phase 0 baseline
-- Note    : ALTER TRIGGER is DDL and ends the current transaction with an
--           implicit COMMIT. That is why this script is separate from the
--           Go-Live test, which must stay one transaction ending in ROLLBACK
--         . Nothing is pending when the ALTER
--           statements below run.
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name     FORMAT A30
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A22
COLUMN triggering_event FORMAT A34
COLUMN object_name      FORMAT A30
COLUMN object_type      FORMAT A14

-- ---------------------------------------------------------------------
-- 1. All the triggers
-- ---------------------------------------------------------------------
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- ---------------------------------------------------------------------
-- 2. Disable the audit trigger, change a row, prove that no audit row was
--    written, roll back and enable the trigger again
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS audit_rows_before FROM enrollment_audit;

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status FROM user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

-- 1 row updated, but no audit row exists for it
SELECT COUNT(*) AS audit_rows_for_enrollment_1
FROM   enrollment_audit
WHERE  enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_after FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status FROM user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- ---------------------------------------------------------------------
-- 3. Every trigger and the package: VALID and ENABLED
-- ---------------------------------------------------------------------
SELECT o.object_name, o.object_type, o.status AS object_status, t.status AS trigger_status
FROM   user_objects o
       LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE  (o.object_type = 'TRIGGER'
        AND o.object_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                              'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
                              'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                              'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE'))
OR     (o.object_type IN ('PACKAGE', 'PACKAGE BODY')
        AND o.object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG'))
ORDER  BY o.object_type, o.object_name;

-- Self-check(a problem = not VALID, or a trigger not ENABLED)
SELECT COUNT(*) AS problems
FROM   user_objects o
       LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE  o.object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
AND    (o.object_name LIKE 'TRG\_%' ESCAPE '\' OR o.object_name = 'REPORT_PKG')
AND    (o.status <> 'VALID' OR (o.object_type = 'TRIGGER' AND t.status <> 'ENABLED'));

-- ---------------------------------------------------------------------
-- 4. The three Phase 0 baseline queries with addition that the triggers are in place
--    Compare with the output of 01_setup_and_baseline.sql
-- ---------------------------------------------------------------------
-- Query 1: Grade mismatches.
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name  AS student_name,
       c.course_code,
       e.score,
       e.grade                              AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END                                  AS correct_grade
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '#') <> CASE
                              WHEN e.score >= 90 THEN 'A'
                              WHEN e.score >= 80 THEN 'B'
                              WHEN e.score >= 70 THEN 'C'
                              WHEN e.score >= 60 THEN 'D'
                              ELSE 'F'
                            END
ORDER  BY e.enrollment_id;

-- Query 2: Capacity check.

SELECT c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
       JOIN enrollments e
         ON e.course_id = c.course_id
        AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER  BY c.course_code;

-- Query 3: Formatting check.

SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.email
FROM   students s
WHERE  s.email      <> LOWER(s.email)
OR     s.first_name <> INITCAP(s.first_name)
OR     s.last_name  <> INITCAP(s.last_name)
ORDER  BY s.student_id;

-- Row counts of the three queries 
SELECT (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.score IS NOT NULL
        AND    NVL(e.grade, '#') <> CASE
                                      WHEN e.score >= 90 THEN 'A'
                                      WHEN e.score >= 80 THEN 'B'
                                      WHEN e.score >= 70 THEN 'C'
                                      WHEN e.score >= 60 THEN 'D'
                                      ELSE 'F'
                                    END)                    AS q1_grade_mismatches,
       (SELECT COUNT(*)
        FROM   (SELECT c.course_id
                FROM   courses c
                       JOIN enrollments e
                         ON e.course_id = c.course_id
                        AND e.status    = 'Active'
                GROUP  BY c.course_id, c.max_students
                HAVING COUNT(e.enrollment_id) > c.max_students)) AS q2_over_capacity,
       (SELECT COUNT(*)
        FROM   students s
        WHERE  s.email      <> LOWER(s.email)
        OR     s.first_name <> INITCAP(s.first_name)
        OR     s.last_name  <> INITCAP(s.last_name))        AS q3_formatting
FROM   dual;

