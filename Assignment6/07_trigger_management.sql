
-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/07_trigger_management.sql (Phase 5.2)

SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 200;

-- 1. List all triggers in the current schema from USER_TRIGGERS
PROMPT === 1. USER_TRIGGERS INVENTORY ===
SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- 2. Disable trg_enrollments_audit, test UPDATE on enrollment_id = 1, confirm no audit row,
--    ROLLBACK, and re-enable trg_enrollments_audit
PROMPT === 2. DISABLE AUDIT TRIGGER, TEST UPDATE, VERIFY NO AUDIT ROW, ROLLBACK, RE-ENABLE ===
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET    score = score
WHERE  enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_after_disable
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Verify every trigger and package is VALID and ENABLED
PROMPT === 3. TRIGGER & PACKAGE VALID AND ENABLED CHECK ===
SELECT t.trigger_name,
       t.table_name,
       t.status AS trigger_status,
       o.status AS object_status
FROM   user_triggers t
JOIN   user_objects  o
       ON o.object_name = t.trigger_name
      AND o.object_type = 'TRIGGER'
ORDER  BY t.trigger_name;

SELECT object_name,
       object_type,
       status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND  object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG')
ORDER  BY object_name, object_type;

-- 4. Re-run Phase 0 baseline queries
PROMPT === 4A. PHASE 0 BASELINE: COURSE CAPACITY & FILL RATE ===
SELECT c.course_id,
       c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS enrolled_count,
       CASE
           WHEN c.max_students IS NULL OR c.max_students = 0 THEN NULL
           ELSE ROUND((COUNT(e.enrollment_id) / c.max_students) * 100, 2)
       END AS fill_rate_pct
FROM   courses c
LEFT   JOIN enrollments e
       ON e.course_id = c.course_id
GROUP  BY c.course_id,
          c.course_code,
          c.course_name,
          c.max_students
ORDER  BY c.course_id;

PROMPT === 4B. PHASE 0 BASELINE: STUDENT GPA & ENROLLMENT SUMMARY ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.department,
       s.gpa,
       s.status,
       COUNT(e.enrollment_id) AS total_enrollments
FROM   students s
LEFT   JOIN enrollments e
       ON e.student_id = s.student_id
GROUP  BY s.student_id,
          s.first_name,
          s.last_name,
          s.department,
          s.gpa,
          s.status
ORDER  BY s.student_id;

PROMPT === 4C. PHASE 0 BASELINE: UNGRADED / WAITING ENROLLMENTS ===
SELECT e.enrollment_id,
       e.student_id,
       e.course_id,
       e.enroll_date,
       e.status,
       e.score,
       e.grade
FROM   enrollments e
WHERE  e.score IS NULL
   OR  e.grade IS NULL
   OR  EXISTS (
           SELECT 1
           FROM   enrollments e2
           WHERE  e2.enrollment_id = e.enrollment_id
             AND  e2.score IS NULL
       )
ORDER  BY e.enrollment_id;