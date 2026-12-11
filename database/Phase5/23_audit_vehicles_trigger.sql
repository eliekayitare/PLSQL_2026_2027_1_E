create or replace trigger trg_audit_vehicles
after insert or update or delete on vehicles
for each row
begin
    if inserting then
        insert into audit_log (
            table_name, record_id, action_type,
            new_values, changed_at
        ) values (
            'VEHICLES',
            :new.vehicle_id,
            'INSERT',
            'plate=' || :new.plate_no ||
            ', status=' || :new.status,
            systimestamp
        );

    elsif updating then
        insert into audit_log (
            table_name, record_id, action_type,
            old_values, new_values, changed_at
        ) values (
            'VEHICLES',
            :new.vehicle_id,
            'UPDATE',
            'status=' || :old.status,
            'status=' || :new.status,
            systimestamp
        );

    elsif deleting then
        insert into audit_log (
            table_name, record_id, action_type,
            old_values, changed_at
        ) values (
            'VEHICLES',
            :old.vehicle_id,
            'DELETE',
            'plate=' || :old.plate_no,
            systimestamp
        );
    end if;
end;
/