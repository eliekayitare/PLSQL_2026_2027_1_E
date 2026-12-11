
-- Trigger: history of accounts made active or inactive.
-- History of account changes
CREATE OR REPLACE TRIGGER trg_user_audit
AFTER UPDATE OF status ON app_users
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
    VALUES (fn_app_user, 'UPDATE', 'APP_USERS', :NEW.user_id, :NEW.status);
END;
/

-- Check
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'TRG_USER_AUDIT';
