
-- ============================================================
-- ASSIGNMENT 6: PHASE 5.2 - TRIGGER MANAGEMENT
-- File: 07_trigger_management.sql
-- Purpose: Demonstrate trigger administration and verification
-- Author: MANZI KEVIN | ID: 28242
-- ============================================================

SET SERVEROUTPUT ON;

-- ------------------------------------------------------------
-- 1. LIST ALL TRIGGERS AND THEIR CURRENT STATUS
-- ------------------------------------------------------------

PROMPT PHASE 5.2 - INITIAL TRIGGER STATUS

SELECT trigger_name,
       triggering_event,
       table_name,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- ------------------------------------------------------------
-- 2. CHECK THAT THE SCORE TRIGGER IS CURRENTLY ENABLED
-- ------------------------------------------------------------

PROMPT CHECK SCORE TRIGGER BEFORE DISABLING

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_SCORE';

-- ------------------------------------------------------------
-- 3. DISABLE THE SCORE VALIDATION TRIGGER
-- ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_score DISABLE;

PROMPT SCORE TRIGGER DISABLED

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_SCORE';

-- ------------------------------------------------------------
-- 4. PERFORM A CONTROLLED SCORE UPDATE
-- Enrollment 1 currently has score 92.5.
-- The same value is assigned to demonstrate the update.
-- ------------------------------------------------------------

PROMPT CONTROLLED SCORE UPDATE

UPDATE enrollments
SET score = 92.5
WHERE enrollment_id = 1;

PROMPT CONTROLLED UPDATE COMPLETED

SELECT enrollment_id, score, grade, status
FROM enrollments
WHERE enrollment_id = 1;

-- ------------------------------------------------------------
-- 5. RE-ENABLE THE SCORE VALIDATION TRIGGER
-- ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_score ENABLE;

PROMPT SCORE TRIGGER RE-ENABLED

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_SCORE';

-- ------------------------------------------------------------
-- 6. VERIFY THAT ALL TRIGGERS ARE ENABLED
-- ------------------------------------------------------------

PROMPT FINAL TRIGGER STATUS

SELECT trigger_name,
       table_name,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- ------------------------------------------------------------
-- 7. VERIFY TRIGGER OBJECT VALIDITY
-- ------------------------------------------------------------

PROMPT TRIGGER COMPILATION STATUS

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type = 'TRIGGER'
ORDER BY object_name;

-- ------------------------------------------------------------
-- 8. FINAL VERIFICATION
-- ------------------------------------------------------------

DECLARE
    v_disabled NUMBER;
    v_invalid  NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_disabled
    FROM user_triggers
    WHERE status <> 'ENABLED';

    SELECT COUNT(*)
    INTO v_invalid
    FROM user_objects
    WHERE object_type = 'TRIGGER'
      AND status <> 'VALID';

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('TRIGGER MANAGEMENT VERIFICATION');
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('Disabled triggers: ' || v_disabled);
    DBMS_OUTPUT.PUT_LINE('Invalid triggers: ' || v_invalid);

    IF v_disabled = 0 AND v_invalid = 0 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: All triggers are ENABLED and VALID.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('CHECK: Some triggers need attention.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('====================================');
END;
/

-- ============================================================
-- END OF PHASE 5.2
-- ============================================================
