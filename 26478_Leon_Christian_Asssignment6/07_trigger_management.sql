-- ============================================================================
-- PHASE 5: Trigger Management Script
-- Student: Leon Christian | ID: 26478
-- Assignment 6: Guarding the Registrar Data – Triggers
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- STEP 1: List all triggers with details
-- ===========================================
PROMPT === TRIGGER INVENTORY ===
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
WHERE trigger_name LIKE 'TRG_%'
ORDER BY table_name, trigger_name;

-- ===========================================
-- STEP 2: Disable audit trigger, test, re-enable
-- ===========================================
PROMPT
PROMPT === TESTING DISABLE/ENABLE ===

-- DDL commits implicitly; run this script without unrelated pending changes.
ALTER TRIGGER trg_enrollments_audit DISABLE;

DECLARE
    v_audit_before NUMBER;
    v_audit_after  NUMBER;
    v_updated_rows NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_audit_before
    FROM enrollment_audit
    WHERE enrollment_id = 1;

    UPDATE enrollments SET score = score WHERE enrollment_id = 1;
    v_updated_rows := SQL%ROWCOUNT;

    SELECT COUNT(*) INTO v_audit_after
    FROM enrollment_audit
    WHERE enrollment_id = 1;
    
    IF v_updated_rows = 0 THEN
        DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment 1 was not found');
    ELSIF v_audit_after = v_audit_before THEN
        DBMS_OUTPUT.PUT_LINE('PASS: No audit row created (trigger was disabled)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Audit row count changed from ' || v_audit_before ||
            ' to ' || v_audit_after);
    END IF;
    ROLLBACK;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

ALTER TRIGGER trg_enrollments_audit ENABLE;
PROMPT Audit trigger re-enabled

-- ===========================================
-- STEP 3: Verify all triggers and package are VALID/ENABLED
-- ===========================================
PROMPT
PROMPT === VALIDATION CHECK ===

SELECT t.trigger_name, t.status AS trigger_status, 
       o.status AS pkg_status
FROM user_triggers t
LEFT JOIN user_objects o ON o.object_name = 'TRG_SUPPORT_PKG' 
                        AND o.object_type = 'PACKAGE'
WHERE t.trigger_name LIKE 'TRG_%'
ORDER BY t.trigger_name;

-- ===========================================
-- STEP 4: Re-run Phase 0 baselines
-- ===========================================
PROMPT
PROMPT === PHASE 0 BASELINES (POST-TRIGGERS) ===

PROMPT Grade mismatches:
SELECT COUNT(*) AS mismatch_count FROM enrollments e
WHERE e.score IS NOT NULL
AND e.grade != CASE 
    WHEN e.score >= 90 THEN 'A'
    WHEN e.score >= 80 THEN 'B'
    WHEN e.score >= 70 THEN 'C'
    WHEN e.score >= 60 THEN 'D'
    ELSE 'F'
END;

PROMPT Capacity violations:
SELECT COUNT(*) AS violation_count FROM courses c
WHERE (SELECT COUNT(*) FROM enrollments e 
       WHERE e.course_id = c.course_id AND e.status = 'Active') > c.max_students;

PROMPT Formatting issues:
SELECT COUNT(*) AS format_issues FROM students
WHERE first_name != INITCAP(TRIM(first_name))
   OR last_name != INITCAP(TRIM(last_name))
   OR email != LOWER(TRIM(email));

PROMPT Compare these counts with Phase 0; trigger deployment should not alter existing rows.