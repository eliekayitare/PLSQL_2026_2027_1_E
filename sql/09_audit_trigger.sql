-- ==========================================================
-- step 15: trigger 2 - rollback audit trail (innovation 6)
-- why: to keep a json copy of old data whenever an alert changes
-- ==========================================================
create or replace trigger trg_audit_alerts
after update on alerts
for each row
declare
    -- changed from json to varchar2 to avoid pls-00382
    v_old_json varchar2(4000); 
    v_new_json varchar2(4000);
begin
    -- convert the old row data into a json object
    v_old_json := json_object(
        'alert_id' value :old.alert_id,
        'severity' value :old.severity,
        'message' value :old.message,
        'status' value :old.status
    );

    -- convert the new row data into a json object
    v_new_json := json_object(
        'alert_id' value :new.alert_id,
        'severity' value :new.severity,
        'message' value :new.message,
        'status' value :new.status
    );

    -- insert the record into the audit history table
    insert into audit_history (
        table_name,
        action_type,
        record_id,
        changed_by,
        old_data,
        new_data
    ) values (
        'alerts',
        'update',
        :old.alert_id,
        user, -- captures the database user who made the change
        v_old_json,
        v_new_json
    );
end;
/



-- update the status of alert id 2
update alerts 
set status = 'approved' 
where alert_id = 2;

commit;

-- check the audit history
select audit_id, table_name, action_type, record_id, old_data, new_data 
from audit_history;