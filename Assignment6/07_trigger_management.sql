
-- =========================================================
-- ASSIGNMENT 6 - TRIGGER MANAGEMENT
-- Student ID: 29204
-- Student: Uwanyana Ornella
-- Branch: 29204_UWANYANA_Ornella_assignment6
-- =========================================================

SET SERVEROUTPUT ON;

PROMPT ======================================
PROMPT 1. LIST ALL TRIGGERS
PROMPT ======================================

SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;


PROMPT ======================================
PROMPT 2. DISABLE AUDIT TRIGGER
PROMPT ======================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

PROMPT Updating enrollment 1 while audit trigger is disabled...

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

PROMPT Checking audit records for enrollment 1...

SELECT COUNT(*) AS audit_records_found
FROM enrollment_audit
WHERE enrollment_id = 1;

PROMPT Rolling back the test update...

ROLLBACK;

PROMPT Enabling audit trigger again...

ALTER TRIGGER trg_enrollments_audit ENABLE;


PROMPT ======================================
PROMPT 3. CHECK TRIGGERS AND PACKAGE
PROMPT ======================================

SELECT trigger_name, status
FROM user_triggers
ORDER BY trigger_name;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'TRG_SUPPORT_PKG',
    'TRG_SUPPORT_PKG'
)
ORDER BY object_type;


PROMPT ======================================
PROMPT 4. PHASE 0 BASELINE CHECKS
PROMPT ======================================

PROMPT Grade mismatches:

SELECT COUNT(*) AS grade_mismatches
FROM enrollments e
WHERE e.score IS NOT NULL
AND e.grade <> reg_util_pkg.letter_grade(e.score);


PROMPT Capacity violations:

SELECT COUNT(*) AS capacity_violations
FROM (
    SELECT e.course_id
    FROM enrollments e
    WHERE e.status = 'Active'
    GROUP BY e.course_id
    HAVING COUNT(*) > (
        SELECT c.max_students
        FROM courses c
        WHERE c.course_id = e.course_id
    )
);


PROMPT Student formatting issues:

SELECT COUNT(*) AS student_formatting_issues
FROM students
WHERE first_name <> TRIM(first_name)
   OR last_name <> TRIM(last_name)
   OR email <> LOWER(TRIM(email));


PROMPT ======================================
PROMPT TRIGGER MANAGEMENT COMPLETE
PROMPT ======================================


SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';