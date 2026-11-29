

-- PHASE 5.2: TRIGGER MANAGEMENT
-- Project: Guarding the Registrar Data - Assignment 6
-- Author: Gisele Ihimbazwe
-- Student ID: 28390

SET SERVEROUTPUT ON;


SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;


-- ---------------------------------------------------------
-- 2. CHECK AUDIT ROWS BEFORE DISABLING THE AUDIT TRIGGER
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 2. AUDIT ROWS BEFORE TEST =====

SELECT COUNT(*) AS audit_rows_before
FROM enrollment_audit
WHERE enrollment_id = 1;


-- ---------------------------------------------------------
-- 3. DISABLE THE AUDIT TRIGGER
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 3. DISABLING AUDIT TRIGGER =====

ALTER TRIGGER trg_enrollments_audit DISABLE;


-- ---------------------------------------------------------
-- 4. UPDATE AN ENROLLMENT WHILE AUDIT TRIGGER IS DISABLED
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 4. UPDATE WITH AUDIT TRIGGER DISABLED =====

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;


-- ---------------------------------------------------------
-- 5. VERIFY THAT NO NEW AUDIT ROW WAS WRITTEN
-- Compare this count with the count before the test.
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 5. VERIFY NO NEW AUDIT RECORD =====

SELECT COUNT(*) AS audit_rows_after
FROM enrollment_audit
WHERE enrollment_id = 1;


-- ---------------------------------------------------------
-- 6. ROLLBACK THE TEST UPDATE
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 6. ROLLING BACK TEST UPDATE =====

ROLLBACK;


-- ---------------------------------------------------------
-- 7. ENABLE THE AUDIT TRIGGER AGAIN
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 7. ENABLING AUDIT TRIGGER AGAIN =====

ALTER TRIGGER trg_enrollments_audit ENABLE;


-- ---------------------------------------------------------
-- 8. VERIFY ALL TRIGGERS ARE ENABLED
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 8. TRIGGER STATUS VERIFICATION =====

SELECT
    trigger_name,
    status
FROM user_triggers
ORDER BY trigger_name;


-- ---------------------------------------------------------
-- 9. VERIFY TRIGGERS AND SUPPORT PACKAGE ARE VALID
-- Packages have VALID status; triggers have ENABLED status.
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 9. OBJECT VALIDITY CHECK =====

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
  AND (
      object_type = 'TRIGGER'
      OR object_name = 'TRG_SUPPORT_PKG'
  )
ORDER BY object_type, object_name;


-- ---------------------------------------------------------
-- 10. PHASE 0 BASELINE QUERY 1: GRADE MISMATCHES
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 10. BASELINE: GRADE MISMATCHES =====

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        WHEN e.score >= 0 THEN 'F'
        ELSE NULL
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
  AND e.grade <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          WHEN e.score >= 0 THEN 'F'
          ELSE NULL
      END;


-- ---------------------------------------------------------
-- 11. PHASE 0 BASELINE QUERY 2: COURSE CAPACITY
-- ---------------------------------------------------------

PROMPT
PROMPT ===== 11. BASELINE: COURSE CAPACITY =====

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;





PROMPT ===== 12. BASELINE: STUDENT FORMATTING =====

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);


PROMPT
PROMPT ===== PHASE 5.2 TRIGGER MANAGEMENT COMPLETED =====
