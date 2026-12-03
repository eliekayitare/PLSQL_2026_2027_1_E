-- =========================================================================
-- SCRIPT: 07_trigger_management.sql
-- Phase 5.2: Trigger Management, Disabling/Enabling, and Baseline Verification
-- Author: Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- 1. List all triggers from USER_TRIGGERS with table, type, triggering event, and status
SELECT trigger_name, table_name, trigger_type, triggering_event, status FROM user_triggers ORDER BY table_name, trigger_name;

-- 2. Test disabling audit trigger, performing update, verifying no audit row, rollback, and enabling
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

-- Verify no audit row written for enrollment_id = 1 after this timestamp
DECLARE
v_audit_cnt NUMBER;
BEGIN
SELECT COUNT(*) INTO v_audit_cnt FROM enrollment_audit WHERE enrollment_id = 1 AND changed_at >= SYSTIMESTAMP - INTERVAL '1' MINUTE;
DBMS_OUTPUT.PUT_LINE('Audit rows written while disabled: ' || v_audit_cnt || ' (Expected 0)');
END;
/

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Verify all triggers and packages are VALID and ENABLED
SELECT object_name, object_type, status FROM user_objects WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY') ORDER BY object_type, object_name;
-- 4. Re-run Phase 0 baseline queries to verify system cleanliness
SELECT 'Grade Mismatches' AS check_name, COUNT(*) AS issues FROM enrollments e JOIN courses c ON e.course_id = c.course_id WHERE e.score IS NOT NULL  AND NVL(e.grade, 'X') <> reg_util_pkg.letter_grade(e.score);

SELECT 'Capacity Overflows' AS check_name, COUNT(*) AS issues FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id AND e.status = 'Active' GROUP BY c.course_id, c.max_students HAVING COUNT(e.enrollment_id) > c.max_students;
SELECT 'Formatting Issues' AS check_name, COUNT(*) AS issues FROM students WHERE email <> LOWER(email) OR first_name <> INITCAP(first_name) OR last_name <> INITCAP(last_name);