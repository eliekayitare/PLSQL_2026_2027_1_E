-- ===========================================
-- ASSIGNMENT : 6
-- FILE : 07_trigger_management.sql
-- PHASE : TRIGGER MANAGEMENT
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================


-- ===========================================
-- SECTION 1 : DISPLAY ALL TRIGGERS
-- Purpose : Check trigger status and configuration
-- ===========================================

SELECT trigger_name,
       table_name,
       triggering_event,
       trigger_type,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;


-- ===========================================
-- SECTION 2 : DISABLE AUDIT TRIGGER
-- TRIGGER : trg_enrollments_audit
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R7
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

ALTER TRIGGER trg_enrollments_audit DISABLE;


-- Verify that the audit trigger is disabled

SELECT trigger_name,
       status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- ===========================================
-- SECTION 3 : TEST AUDIT TRIGGER DISABLED
-- Purpose : Confirm that updates are not audited
-- ===========================================

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;


-- Check audit records for enrollment 1

SELECT COUNT(*) AS audit_records
FROM enrollment_audit
WHERE enrollment_id = 1;


-- Restore the test update

ROLLBACK;


-- ===========================================
-- SECTION 4 : RE-ENABLE AUDIT TRIGGER
-- TRIGGER : trg_enrollments_audit
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R7
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

ALTER TRIGGER trg_enrollments_audit ENABLE;


-- Verify that the audit trigger is enabled

SELECT trigger_name,
       status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- ===========================================
-- SECTION 5 : FINAL TRIGGER STATUS
-- Purpose : Confirm all assignment triggers are enabled
-- ===========================================

SELECT trigger_name,
       table_name,
       status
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
ORDER BY trigger_name;


-- ===========================================
-- SECTION 6 : FINAL PACKAGE STATUS
-- Purpose : Confirm supporting packages are valid
-- ===========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name IN (
    'TRG_SUPPORT_PKG',
    'REG_UTIL_PKG',
    'REPORT_PKG'
)
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;


-- ===========================================
-- END OF TRIGGER MANAGEMENT
-- ===========================================