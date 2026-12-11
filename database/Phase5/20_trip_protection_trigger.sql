create or replace trigger trg_protect_completed_trip
before update or delete on trips
for each row
declare
    v_payment_count number;
begin
    if :old.status = 'completed' then
        raise_application_error(
            -20150,
            'Completed trips cannot be modified or deleted.'
        );
    end if;

    select count(*)
    into v_payment_count
    from invoices i
    join payments p
      on p.invoice_id = i.invoice_id
    where i.shipment_id = :old.shipment_id;

    if v_payment_count > 0 then
        raise_application_error(
            -20151,
            'Financially posted trips cannot be modified or deleted.'
        );
    end if;
end;
/