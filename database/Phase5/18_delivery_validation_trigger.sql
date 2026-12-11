create or replace trigger trg_validate_delivery
before insert or update on shipment_events
for each row
begin
    if :new.event_status = 'delivered' then

        if :new.proof_ref is null
           or trim(:new.proof_ref) is null then
            raise_application_error(
                -20130,
                'Delivery requires proof of delivery.'
            );
        end if;

    end if;

end;
/