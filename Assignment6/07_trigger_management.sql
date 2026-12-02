-- ==========================================
-- FILE: 07_trigger_management.sql
-- ==========================================
SET SERVEROUTPUT ON

PROMPT ===== 1. LIST ALL TRIGGERS =====
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
ORDER BY trigger_name;

PROMPT ===== 2. TEST DISABLING AUDIT TRIGGER =====
ALTER TRIGGER trg_enrollments_audit DISABLE;

-- This update should NOT create an audit row
UPDATE enrollments SET score = score WHERE enrollment_id = 1;
SELECT COUNT(*) AS audit_rows_for_eid_1 FROM enrollment_audit WHERE enrollment_id = 1;
ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT ===== 3. VERIFY ALL TRIGGERS AND PACKAGE ARE VALID =====
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
  AND object_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT', 'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT', 'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE', 'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE', 'TRG_SUPPORT_PKG', 'REPORT_PKG')
ORDER BY object_type, object_name;

PROMPT ===== 4. RUN PHASE 0 BASELINE QUERIES AGAIN =====
-- 4a. Grade mismatches
SELECT e.enrollment_id, s.first_name||' '||s.last_name AS student_name, c.course_code, 
       e.score, e.grade AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END AS correct_grade
FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses c ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND e.grade <> CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END;

-- 4b. Capacity check
SELECT c.course_code, c.max_students, COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
  JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

-- 4c. Formatting check
SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email) 
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);