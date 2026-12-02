

SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

PROMPT
PROMPT ============================================================
PROMPT 1. LIST ALL TRIGGERS
PROMPT ============================================================

COLUMN trigger_name FORMAT A35;
COLUMN table_name FORMAT A25;
COLUMN trigger_type FORMAT A25;
COLUMN triggering_event FORMAT A40;
COLUMN status FORMAT A10;

SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;


PROMPT
PROMPT ============================================================
PROMPT 2. CAPTURE AUDIT COUNT BEFORE DISABLING THE TRIGGER
PROMPT ============================================================

VARIABLE audit_before NUMBER;
VARIABLE audit_after NUMBER;

BEGIN
    SELECT COUNT(*)
    INTO :audit_before
    FROM enrollment_audit;
END;
/

PRINT audit_before;


PROMPT
PROMPT ============================================================
PROMPT 3. DISABLE AUDIT TRIGGER
PROMPT ============================================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

PROMPT
PROMPT Confirm the audit trigger is disabled:

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


PROMPT
PROMPT ============================================================
PROMPT 4. UPDATE ENROLLMENT 1 WHILE AUDIT TRIGGER IS DISABLED
PROMPT ============================================================

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

PROMPT
PROMPT Check the audit count after the update:

BEGIN
    SELECT COUNT(*)
    INTO :audit_after
    FROM enrollment_audit;
END;
/

PRINT audit_after;

PROMPT
PROMPT Compare audit counts:

SELECT :audit_before AS audit_rows_before,
       :audit_after AS audit_rows_after,
       CASE
           WHEN :audit_before = :audit_after
           THEN 'PASS: No audit row was written'
           ELSE 'FAIL: Audit row count changed'
       END AS audit_test
FROM dual;


PROMPT
PROMPT ============================================================
PROMPT 5. ROLLBACK THE UPDATE
PROMPT ============================================================

ROLLBACK;

PROMPT Update rolled back.


PROMPT
PROMPT ============================================================
PROMPT 6. ENABLE THE AUDIT TRIGGER AGAIN
PROMPT ============================================================

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


PROMPT
PROMPT ============================================================
PROMPT 7. CHECK TRIGGER AND PACKAGE VALIDITY
PROMPT ============================================================

COLUMN object_name FORMAT A40;
COLUMN object_type FORMAT A20;
COLUMN status FORMAT A10;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
  AND (
      object_name LIKE 'TRG_%'
      OR object_name IN (
          'REGISTRAR_PKG',
          'REPORT_PKG',
          'REG_UTIL_PKG',
          'TRG_SUPPORT_PKG'
      )
  )
ORDER BY object_type, object_name;


PROMPT
PROMPT Check that every trigger is VALID and ENABLED:

SELECT
    COUNT(*) AS total_triggers,
    SUM(CASE WHEN o.status = 'VALID' THEN 1 ELSE 0 END)
        AS valid_triggers,
    SUM(CASE WHEN t.status = 'ENABLED' THEN 1 ELSE 0 END)
        AS enabled_triggers
FROM user_triggers t
JOIN user_objects o
  ON o.object_name = t.trigger_name
 AND o.object_type = 'TRIGGER';


PROMPT
PROMPT ============================================================
PROMPT 8. PHASE 0 BASELINE QUERY 1 - GRADE MISMATCHES
PROMPT ============================================================

-- Replace this query with your exact Phase 0 baseline query
-- if its original definition differs.
SELECT COUNT(*) AS grade_mismatches
FROM enrollments
WHERE score IS NOT NULL
  AND grade <> reg_util_pkg.letter_grade(score);


PROMPT
PROMPT ============================================================
PROMPT 9. PHASE 0 BASELINE QUERY 2 - ENROLLMENT COUNTS
PROMPT ============================================================

-- Replace with the exact second Phase 0 baseline query.
SELECT COUNT(*) AS total_enrollments
FROM enrollments;


PROMPT
PROMPT ============================================================
PROMPT 10. PHASE 0 BASELINE QUERY 3 - AUDIT COUNTS BY ACTION
PROMPT ============================================================

-- Replace with the exact third Phase 0 baseline query.
SELECT action,
       COUNT(*) AS total
FROM enrollment_audit
GROUP BY action
ORDER BY action;


PROMPT
PROMPT ============================================================
PROMPT END OF TRIGGER MANAGEMENT SCRIPT
PROMPT ============================================================
