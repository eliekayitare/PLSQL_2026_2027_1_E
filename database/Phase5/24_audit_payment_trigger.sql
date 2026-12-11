create or replace trigger trg_audit_payments
after insert or update or delete on payments
for each row
begin
    if inserting then
        insert into audit_log (
            table_name, record_id, action_type,
            new_values, changed_at
        ) values (
            'PAYMENTS',
            :new.payment_id,
            'INSERT',
            'invoice_id=' || :new.invoice_id ||
            ', amount=' || :new.amount,
            systimestamp
        );

    elsif updating then
        insert into audit_log (
            table_name, record_id, action_type,
            old_values, new_values, changed_at
        ) values (
            'PAYMENTS',
            :new.payment_id,
            'UPDATE',
            'amount=' || :old.amount,
            'amount=' || :new.amount,
            systimestamp
        );

    elsif deleting then
        insert into audit_log (
            table_name, record_id, action_type,
            old_values, changed_at
        ) values (
            'PAYMENTS',
            :old.payment_id,
            'DELETE',
            'invoice_id=' || :old.invoice_id ||
            ', amount=' || :old.amount,
            systimestamp
        );
    end if;
end;
/