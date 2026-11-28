-- ===========================================
-- FILE    : 07_trigger_management.sql
-- PHASE   : Phase 5.2 - Trigger Management & Re-Verification
-- RULES   : R1, R4, R5, R7
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================

PROMPT === ALL USER TRIGGERS ===
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
   SET score = score
 WHERE enrollment_id = 1;

PROMPT === AUDIT ROWS AFTER DISABLED UPDATE (SHOULD BE 0) ===
SELECT COUNT(*) AS audit_rows_after_disable
FROM enrollment_audit
WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT === TRIGGER STATUS CHECK ===
SELECT trigger_name, status
FROM user_triggers
ORDER BY trigger_name;

PROMPT === OBJECT VALIDITY CHECK ===
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'TRG_SUPPORT_PKG',
    'REG_UTIL_PKG',
    'REPORT_PKG',
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_MAINTENANCE',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY'
)
ORDER BY object_type, object_name;

PROMPT === RE-RUN BASELINE 1: GRADE MISMATCHES ===
SELECT
    e.enrollment_id,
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
JOIN courses c  ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '#') <> NVL(
        CASE
            WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
            WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
            WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
            WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
            ELSE 'F'
        END, '#'
      )
ORDER BY e.enrollment_id;

PROMPT === RE-RUN BASELINE 2: CAPACITY CHECK ===
SELECT
    c.course_id,
    c.course_code,
    c.max_capacity,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_capacity
HAVING COUNT(e.enrollment_id) > c.max_capacity
ORDER BY c.course_id;

PROMPT === RE-RUN BASELINE 3: FORMATTING CHECK ===
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name  <> INITCAP(TRIM(last_name))
ORDER BY student_id;