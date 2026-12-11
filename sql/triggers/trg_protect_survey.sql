
-- Trigger: survey rows cannot be changed or deleted (-20011).
-- Survey rows are history: nobody may change or delete them
CREATE OR REPLACE TRIGGER trg_protect_survey
BEFORE UPDATE OR DELETE ON harvest_records
FOR EACH ROW
WHEN (OLD.entered_by IS NULL)
BEGIN
    RAISE_APPLICATION_ERROR(-20011, 'Survey record ' || :OLD.record_id
        || ' is protected history: it cannot be changed or deleted.');
END;
/

-- Check
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'TRG_PROTECT_SURVEY';
