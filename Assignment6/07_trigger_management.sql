-- ===========================================
-- SCRIPT  : 07_trigger_management.sql
-- Purpose : Phase 5.2 - trigger management for the DBA
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

PROMPT ===== 1. All triggers =====
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
ORDER BY table_name, trigger_name;

PROMPT ===== 2. Disable trg_enrollments_audit and prove no audit row is written =====
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

VARIABLE v_aud_before NUMBER
EXEC SELECT COUNT(*) INTO :v_aud_before FROM enrollment_audit;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT :v_aud_before                       AS audit_rows_before,
       (SELECT COUNT(*) FROM enrollment_audit) AS audit_rows_after,
       (SELECT COUNT(*) FROM enrollment_audit) - :v_aud_before AS new_audit_rows
FROM dual;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT ===== 3. Every trigger and package is VALID and ENABLED =====
SELECT o.object_name, o.object_type, o.status AS validity, t.status AS enabled
FROM user_objects o
LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE o.object_type = 'TRIGGER'
   OR o.object_name IN ('TRG_SUPPORT_PKG', 'REG_UTIL_PKG', 'REG_CONSTANTS_PKG', 'REPORT_PKG', 'REGISTRAR_PKG')
ORDER BY o.object_type, o.object_name;

PROMPT ===== 4. Phase 0 baseline queries again =====
PROMPT ===== Baseline 1: Grade mismatches =====
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '-') <> CASE
                             WHEN e.score >= 90 THEN 'A'
                             WHEN e.score >= 80 THEN 'B'
                             WHEN e.score >= 70 THEN 'C'
                             WHEN e.score >= 60 THEN 'D'
                             ELSE 'F'
                           END
ORDER BY e.enrollment_id;

PROMPT ===== Baseline 2: Courses over capacity =====
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_code;

PROMPT ===== Baseline 3: Formatting problems in STUDENTS =====
SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
ORDER BY student_id;
