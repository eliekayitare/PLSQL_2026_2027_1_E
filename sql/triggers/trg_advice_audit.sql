
-- Trigger: every advice note is written to the history


CREATE OR REPLACE TRIGGER trg_advice_audit
AFTER INSERT ON advisory_notes
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
    VALUES (fn_app_user, 'INSERT', 'ADVISORY_NOTES', :NEW.note_id,
            'advice on record ' || :NEW.record_id);
END;
/

-- Check
SELECT trigger_name, table_name, status FROM user_triggers
WHERE  trigger_name = 'TRG_ADVICE_AUDIT';
