
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- PHASE 5.2: TRIGGER MANAGEMENT
-- Student: Umwali Keza Kenia
-- Student ID: 29079
-- ============================================================

-- ------------------------------------------------------------
-- TEST 5.2.1: LIST ALL USER TRIGGERS
-- Purpose: Display trigger names, tables, types, events,
--          and enabled/disabled status.
-- ------------------------------------------------------------

SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;


-- ------------------------------------------------------------
-- TEST 5.2.2: RECORD AUDIT BASELINE
-- Purpose: Record the existing audit count before disabling
--          the enrollment audit trigger.
-- ------------------------------------------------------------

SELECT COUNT(*) AS audit_rows_before
FROM enrollment_audit;


-- ------------------------------------------------------------
-- TEST 5.2.3: DISABLE ENROLLMENT AUDIT TRIGGER
-- ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_audit DISABLE;

-- Verify that the trigger is disabled.
SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- ------------------------------------------------------------
-- TEST 5.2.4: UPDATE ENROLLMENT WITH AUDIT TRIGGER DISABLED
-- Purpose: Confirm that no audit record is generated.
-- ------------------------------------------------------------

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

-- Check the audit table.
SELECT COUNT(*) AS audit_rows_after
FROM enrollment_audit;


-- ------------------------------------------------------------
-- TEST 5.2.5: ROLLBACK TEMPORARY ENROLLMENT UPDATE
-- ------------------------------------------------------------

ROLLBACK;

-- Confirm the audit table remains unchanged.
SELECT COUNT(*) AS audit_rows_after_rollback
FROM enrollment_audit;


-- ------------------------------------------------------------
-- TEST 5.2.6: RE-ENABLE ENROLLMENT AUDIT TRIGGER
-- ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- Verify that the trigger is enabled again.
SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- ============================================================
-- TEST 5.2.8: REPEAT PHASE 0 BASELINE QUERIES
-- Purpose: Confirm that the database remains consistent
--          after trigger management testing.
-- ============================================================


-- ------------------------------------------------------------
-- BASELINE QUERY 1: GRADE MISMATCHES
-- Expected: 13 original baseline mismatches.
-- ------------------------------------------------------------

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
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
  AND e.grade <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END
ORDER BY e.enrollment_id;


-- ------------------------------------------------------------
-- BASELINE QUERY 2: COURSE CAPACITY
-- Expected: No rows returned.
-- ------------------------------------------------------------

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
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;


-- ------------------------------------------------------------
-- BASELINE QUERY 3: STUDENT FORMATTING
-- Expected: No rows returned.
-- ------------------------------------------------------------

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
ORDER BY student_id;


-- ============================================================
-- END OF PHASE 5.2 TRIGGER MANAGEMENT TESTS
-- ============================================================
