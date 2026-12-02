-- Assignment 6 - Phase 5.2: Trigger Management
-- Name: Ghislaine Isimbi
-- Student ID: 28036

SET LINESIZE 180
COLUMN trigger_name FORMAT A32
COLUMN table_name FORMAT A14
COLUMN trigger_type FORMAT A18
COLUMN triggering_event FORMAT A25
COLUMN trigger_status FORMAT A10
COLUMN compile_status FORMAT A10
COLUMN student_name FORMAT A28

PROMPT === Triggers before the management test ===

SELECT trigger_name, table_name, trigger_type, triggering_event, status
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
ORDER BY table_name, trigger_name;

PROMPT === Audit rows for enrollment 1 before the test ===

SELECT COUNT(*) AS audit_rows_before
FROM enrollment_audit
WHERE enrollment_id = 1;

PROMPT === Disable auditing and update enrollment 1 ===

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
FROM enrollment_audit
WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT === Verify compilation and trigger status ===

SELECT t.trigger_name,
       o.status AS compile_status,
       t.status AS trigger_status
FROM user_triggers t
JOIN user_objects o
  ON o.object_name = t.trigger_name
 AND o.object_type = 'TRIGGER'
WHERE t.trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY t.trigger_name;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG')
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

PROMPT === Baseline 1 - Grade mismatches ===

WITH rounded_scores AS (
    SELECT enrollment_id, student_id, course_id, score, grade,
           ROUND(score * 2) / 2 AS rounded_score
    FROM enrollments
    WHERE score IS NOT NULL
),
expected_grades AS (
    SELECT enrollment_id, student_id, course_id, score, grade,
           CASE
               WHEN rounded_score >= 90 THEN 'A'
               WHEN rounded_score >= 80 THEN 'B'
               WHEN rounded_score >= 70 THEN 'C'
               WHEN rounded_score >= 60 THEN 'D'
               ELSE 'F'
           END AS correct_grade
    FROM rounded_scores
)
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       e.correct_grade
FROM expected_grades e
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id
WHERE e.grade IS NULL OR e.grade <> e.correct_grade
ORDER BY e.enrollment_id;

PROMPT === Baseline 2 - Courses over capacity ===

SELECT c.course_id, c.course_code, c.max_students,
       COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_id;

PROMPT === Baseline 3 - Student formatting issues ===

SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
ORDER BY student_id;