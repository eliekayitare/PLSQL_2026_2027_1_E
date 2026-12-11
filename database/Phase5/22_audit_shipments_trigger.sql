create or replace trigger trg_audit_shipments
after insert or update or delete on shipments
for each row
begin
    if inserting then
        insert into audit_log (
            table_name, record_id, action_type,
            new_values, changed_at
        ) values (
            'SHIPMENTS',
            :new.shipment_id,
            'INSERT',
            'reference=' || :new.reference_no ||
            ', status=' || :new.status,
            systimestamp
        );

    elsif updating then
        insert into audit_log (
            table_name, record_id, action_type,
            old_values, new_values, changed_at
        ) values (
            'SHIPMENTS',
            :new.shipment_id,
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
            'SHIPMENTS',
            :old.shipment_id,
            'DELETE',
            'reference=' || :old.reference_no,
            systimestamp
        );
    end if;
end;
/