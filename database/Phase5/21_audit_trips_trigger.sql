create or replace trigger trg_audit_trips
after insert or update or delete on trips
for each row
begin
    if inserting then
        insert into audit_log (
            table_name,
            record_id,
            action_type,
            new_values,
            changed_at
        ) values (
            'TRIPS',
            :new.trip_id,
            'INSERT',
            'shipment_id=' || :new.shipment_id ||
            ', driver_id=' || :new.driver_id ||
            ', vehicle_id=' || :new.vehicle_id ||
            ', status=' || :new.status,
            systimestamp
        );

    elsif updating then
        insert into audit_log (
            table_name,
            record_id,
            action_type,
            old_values,
            new_values,
            changed_at
        ) values (
            'TRIPS',
            :new.trip_id,
            'UPDATE',
            'status=' || :old.status ||
            ', driver_id=' || :old.driver_id ||
            ', vehicle_id=' || :old.vehicle_id,
            'status=' || :new.status ||
            ', driver_id=' || :new.driver_id ||
            ', vehicle_id=' || :new.vehicle_id,
            systimestamp
        );

    elsif deleting then
        insert into audit_log (
            table_name,
            record_id,
            action_type,
            old_values,
            changed_at
        ) values (
            'TRIPS',
            :old.trip_id,
            'DELETE',
            'shipment_id=' || :old.shipment_id ||
            ', driver_id=' || :old.driver_id ||
            ', vehicle_id=' || :old.vehicle_id ||
            ', status=' || :old.status,
            systimestamp
        );
    end if;
end;
/