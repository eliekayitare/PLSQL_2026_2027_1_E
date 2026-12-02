-- ===========================================
-- Phase 5.2 : Trigger management (DBA script)
-- Author  : Marwan Essameldin | ID: 28860
-- Run AFTER 06_go_live_test.sql (ALTER TRIGGER is DDL = implicit COMMIT).
-- Only the 8 triggers of this project are listed (older triggers such as
-- TRG_UPDATE_SALARY belong to other assignments and are excluded).
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name     FORMAT A32
COLUMN table_name       FORMAT A14
COLUMN trigger_type     FORMAT A18
COLUMN triggering_event FORMAT A28
COLUMN status           FORMAT A9
COLUMN object_name      FORMAT A32
COLUMN object_type      FORMAT A14
COLUMN student_name     FORMAT A22
COLUMN course_code      FORMAT A10
COLUMN stored_grade     FORMAT A12
COLUMN correct_grade    FORMAT A13
COLUMN first_name       FORMAT A15
COLUMN last_name        FORMAT A15
COLUMN email            FORMAT A30

PROMPT === 1. My triggers ===
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE','TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE','TRG_COURSES_PROTECT',
                        'TRG_ENROLLMENTS_AUDIT','TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY','TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY table_name, trigger_name;

PROMPT
PROMPT === 2. Disable audit trigger and prove no audit row is written ===
ALTER TRIGGER trg_enrollments_audit DISABLE;          -- DDL: implicit COMMIT

SELECT COUNT(*) AS audit_rows_before FROM enrollment_audit;
UPDATE enrollments SET score = score WHERE enrollment_id = 1;
SELECT COUNT(*) AS audit_rows_after  FROM enrollment_audit;   -- must be equal
ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT
PROMPT === 3. Everything VALID and ENABLED ===
SELECT t.trigger_name, t.status AS enabled_status, o.status AS valid_status
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name IN ('TRG_STUDENTS_VALIDATE','TRG_ENROLLMENTS_BEFORE_INSERT',
                          'TRG_ENROLLMENTS_SCORE','TRG_COURSES_PROTECT',
                          'TRG_ENROLLMENTS_AUDIT','TRG_STUDENTS_STATUS_CASCADE',
                          'TRG_ENROLLMENTS_CAPACITY','TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY t.trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('TRG_SUPPORT_PKG','REPORT_PKG','REG_UTIL_PKG')
AND    object_type IN ('PACKAGE','PACKAGE BODY')
ORDER  BY object_name, object_type;

PROMPT
PROMPT === 4. Baseline queries again ===
PROMPT >> Baseline 1: Grade mismatches <<
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code, e.score, e.grade AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D'
            ELSE 'F' END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade,'~') <> CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
                                WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D'
                                ELSE 'F' END;

PROMPT >> Baseline 2: Capacity check <<
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

PROMPT >> Baseline 3: Formatting check <<
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email <> LOWER(email) OR first_name <> INITCAP(first_name) OR last_name <> INITCAP(last_name);