create or replace trigger trg_validate_shipment_status
before update of status on shipments
for each row
begin
    if :old.status <> :new.status then

        if not (
            (:old.status = 'created'
             and :new.status in ('loaded', 'cancelled'))

            or (:old.status = 'loaded'
                and :new.status in ('dispatched', 'cancelled'))

            or (:old.status = 'dispatched'
                and :new.status in ('in_transit', 'cancelled'))

            or (:old.status = 'in_transit'
                and :new.status in ('delivered', 'cancelled'))
        ) then
            raise_application_error(
                -20140,
                'Invalid shipment status transition.'
            );
        end if;

    end if;
end;
/