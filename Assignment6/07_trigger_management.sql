
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- PHASE 5.2: TRIGGER MANAGEMENT
-- File: 07_trigger_management.sql
-- ============================================================


-- ============================================================
-- 1. LIST ALL DATABASE TRIGGERS
-- ============================================================

SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;


-- ============================================================
-- 2. CHECK AUDIT COUNT BEFORE THE TEST
-- ============================================================

SELECT COUNT(*) AS audit_count_before
FROM enrollment_audit;


-- ============================================================
-- 3. DISABLE THE ENROLLMENT AUDIT TRIGGER
-- ============================================================

ALTER TRIGGER trg_enrollments_audit DISABLE;


-- ============================================================
-- 4. UPDATE AN ENROLLMENT WHILE AUDIT IS DISABLED
-- ============================================================

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;


-- ============================================================
-- 5. VERIFY THAT NO AUDIT RECORD WAS WRITTEN
-- ============================================================

SELECT COUNT(*) AS audit_count_after
FROM enrollment_audit;


-- ============================================================
-- 6. ROLL BACK THE TEST UPDATE
-- ============================================================

ROLLBACK;


-- ============================================================
-- 7. ENABLE THE ENROLLMENT AUDIT TRIGGER AGAIN
-- ============================================================

ALTER TRIGGER trg_enrollments_audit ENABLE;


-- ============================================================
-- 8. VERIFY THAT ALL TRIGGERS ARE ENABLED
-- ============================================================

SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;


-- ============================================================
-- 9. VERIFY THAT ALL PACKAGES AND PACKAGE BODIES ARE VALID
-- ============================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;


-- ============================================================
-- 10. PHASE 0 BASELINE QUERY 1: GRADE MISMATCHES
-- ============================================================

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
        WHEN e.score IS NOT NULL THEN 'F'
        ELSE NULL
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON s.student_id = e.student_id
JOIN courses c
    ON c.course_id = e.course_id
WHERE e.grade IS NOT NULL
  AND e.grade <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          WHEN e.score IS NOT NULL THEN 'F'
          ELSE NULL
      END;


-- ============================================================
-- 11. PHASE 0 BASELINE QUERY 2: COURSE CAPACITY VIOLATIONS
-- ============================================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;


-- ============================================================
-- 12. PHASE 0 BASELINE QUERY 3: STUDENT FORMATTING VIOLATIONS
-- ============================================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE (email IS NOT NULL AND email <> LOWER(email))
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);


-- ============================================================
-- END OF PHASE 5.2
-- ============================================================
