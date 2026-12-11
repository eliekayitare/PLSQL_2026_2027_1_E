create or replace trigger trg_validate_fuel
before insert or update on fuel_logs
for each row
declare
    v_vehicle_id number;
begin
    if :new.liters <= 0 then
        raise_application_error(
            -20110,
            'Fuel quantity must be greater than zero.'
        );
    end if;

    if :new.cost <= 0 then
        raise_application_error(
            -20111,
            'Fuel cost must be greater than zero.'
        );
    end if;

    if :new.odometer_km < 0 then
        raise_application_error(
            -20112,
            'Odometer reading cannot be negative.'
        );
    end if;

    select vehicle_id
    into v_vehicle_id
    from trips
    where trip_id = :new.trip_id;

    if v_vehicle_id <> :new.vehicle_id then
        raise_application_error(
            -20113,
            'Fuel vehicle does not match the trip vehicle.'
        );
    end if;

end;
/

-- verification
select trigger_name, status
from user_triggers
where trigger_name = 'TRG_VALIDATE_FUEL';