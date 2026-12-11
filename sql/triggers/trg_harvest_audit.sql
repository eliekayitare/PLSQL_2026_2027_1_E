
-- Trigger: history of harvests typed in the app.
-- History of harvests typed in the app
CREATE OR REPLACE TRIGGER trg_harvest_audit
AFTER INSERT OR UPDATE ON harvest_records
FOR EACH ROW
WHEN (NEW.entered_by IS NOT NULL)        -- not the 32,000 survey rows
DECLARE
    v_action VARCHAR2(10) := 'UPDATE';
BEGIN
    IF INSERTING THEN                    -- TRUE when the row is new
        v_action := 'INSERT';
    END IF;
    INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
    VALUES (fn_app_user, v_action, 'HARVEST_RECORDS', :NEW.record_id,
            'harvest=' || :NEW.crop_harvest_kg || ' kg, plot=' || :NEW.plot_no);
END;
/

-- Check
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'TRG_HARVEST_AUDIT';
