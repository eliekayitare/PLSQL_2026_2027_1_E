
-- Trigger: history of officers closing alerts.
-- History of officers' decisions on alerts
CREATE OR REPLACE TRIGGER trg_alert_audit
AFTER UPDATE OF status ON loss_alerts
FOR EACH ROW
WHEN (NEW.status = 'CLOSED' AND OLD.status = 'OPEN')
BEGIN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
    VALUES (fn_app_user, 'CLOSE', 'LOSS_ALERTS', :NEW.alert_id, 'CLOSED');
END;
/

-- Check
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'TRG_ALERT_AUDIT';
