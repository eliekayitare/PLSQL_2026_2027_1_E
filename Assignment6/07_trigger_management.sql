
-- ============================================================
-- Section      : 5.2 - Trigger Management
-- Name    : Nelia Pius Okumu
-- ID      : 28215
-- ============================================================

SET SERVEROUTPUT ON;

------------------------------------------------------------
-- 1. LIST ALL TRIGGERS
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 1. ALL TRIGGERS
 PROMPT ============================================

SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;


------------------------------------------------------------
-- 2. DISABLE AUDIT TRIGGER
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 2. DISABLE AUDIT TRIGGER
 PROMPT ============================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


------------------------------------------------------------
-- 3. UPDATE ENROLLMENT WHILE AUDIT TRIGGER IS DISABLED
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 3. UPDATE WITH AUDIT TRIGGER DISABLED
 PROMPT ============================================

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;


------------------------------------------------------------
-- 4. SHOW THAT NO AUDIT ROW WAS WRITTEN
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 4. VERIFY NO AUDIT ROW WAS WRITTEN
 PROMPT ============================================

SELECT
    COUNT(*) AS audit_rows_for_enrollment_1
FROM enrollment_audit
WHERE enrollment_id = 1;


------------------------------------------------------------
-- 5. ROLLBACK TEST UPDATE
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 5. ROLLBACK
 PROMPT ============================================

ROLLBACK;

PROMPT Test update rolled back.


------------------------------------------------------------
-- 6. ENABLE AUDIT TRIGGER AGAIN
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 6. ENABLE AUDIT TRIGGER
 PROMPT ============================================

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


------------------------------------------------------------
-- 7. VERIFY ALL TRIGGERS ARE VALID AND ENABLED
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 7. TRIGGER STATUS
 PROMPT ============================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type = 'TRIGGER'
ORDER BY object_name;


 PROMPT
 PROMPT ============================================
 PROMPT 8. TRIGGER ENABLED STATUS
 PROMPT ============================================

SELECT
    trigger_name,
    status
FROM user_triggers
ORDER BY trigger_name;


------------------------------------------------------------
-- 8. VERIFY REPORT PACKAGE IS VALID
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 9. REPORT PACKAGE STATUS
 PROMPT ============================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;


------------------------------------------------------------
-- 9. PHASE 0 BASELINE QUERY 1
-- Grade mismatches
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 10. PHASE 0 - GRADE MISMATCHES
 PROMPT ============================================

SELECT COUNT(*) AS grade_mismatches
FROM enrollments
WHERE score IS NOT NULL
  AND grade <> reg_util_pkg.letter_grade(score);


------------------------------------------------------------
-- 10. PHASE 0 BASELINE QUERY 2
-- Capacity violations
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 11. PHASE 0 - CAPACITY VIOLATIONS
 PROMPT ============================================

SELECT COUNT(*) AS capacity_violations
FROM (
    SELECT
        e.course_id
    FROM enrollments e
    JOIN courses c
      ON c.course_id = e.course_id
    WHERE e.status = 'Active'
    GROUP BY e.course_id, c.max_students
    HAVING COUNT(*) > c.max_students
);


------------------------------------------------------------
-- 11. PHASE 0 BASELINE QUERY 3
-- Student formatting issues
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 12. PHASE 0 - STUDENT FORMATTING ISSUES
 PROMPT ============================================

SELECT COUNT(*) AS student_formatting_issues
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(TRIM(email));


------------------------------------------------------------
-- FINAL SUMMARY
------------------------------------------------------------
 PROMPT
 PROMPT ============================================
 PROMPT 07_TRIGGER_MANAGEMENT COMPLETE
 PROMPT ============================================

SELECT
    trigger_name,
    status
FROM user_triggers
ORDER BY trigger_name;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG';

 PROMPT
 PROMPT All trigger-management checks completed.
 PROMPT ============================================