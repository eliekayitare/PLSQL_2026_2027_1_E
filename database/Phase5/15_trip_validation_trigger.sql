create or replace trigger trg_validate_trip
for insert or update of
    shipment_id,
    route_id,
    driver_id,
    vehicle_id,
    trailer_id,
    planned_departure,
    planned_arrival,
    status
on trips
compound trigger

    type trip_id_list is table of trips.trip_id%type
        index by pls_integer;

    v_trip_ids trip_id_list;
    v_count pls_integer := 0;

    before each row is
        v_capacity number;
        v_weight number;
        v_status varchar2(20);
        v_expiry date;
        v_qualification varchar2(15);
    begin
        if :new.planned_arrival is not null
           and :new.planned_arrival <= :new.planned_departure then
            raise_application_error(
                -20101,
                'Planned arrival must be after departure.'
            );
        end if;

        if :new.status in ('planned', 'dispatched', 'in_transit') then

            select qualification_status, license_expiry
            into v_qualification, v_expiry
            from drivers
            where driver_id = :new.driver_id;

            if v_qualification <> 'active'
               or v_expiry < trunc(sysdate) then
                raise_application_error(
                    -20102,
                    'Driver is inactive or licence has expired.'
                );
            end if;

            select capacity_tons, status
            into v_capacity, v_status
            from vehicles
            where vehicle_id = :new.vehicle_id;

            if v_status not in ('available', 'assigned') then
                raise_application_error(
                    -20103,
                    'Vehicle is not available for assignment.'
                );
            end if;

            select weight_tons
            into v_weight
            from shipments
            where shipment_id = :new.shipment_id;

            if v_weight > v_capacity then
                raise_application_error(
                    -20104,
                    'Cargo exceeds vehicle capacity.'
                );
            end if;

            if :new.trailer_id is not null then

                select capacity_tons, status
                into v_capacity, v_status
                from trailers
                where trailer_id = :new.trailer_id;

                if v_status not in ('available', 'assigned') then
                    raise_application_error(
                        -20105,
                        'Trailer is not available for assignment.'
                    );
                end if;

                if v_weight > v_capacity then
                    raise_application_error(
                        -20106,
                        'Cargo exceeds trailer capacity.'
                    );
                end if;

            end if;
        end if;

        if :new.status in ('planned', 'dispatched', 'in_transit') then
            v_count := v_count + 1;
            v_trip_ids(v_count) := :new.trip_id;
        end if;

    exception
        when no_data_found then
            raise_application_error(
                -20107,
                'Driver, vehicle or shipment record was not found.'
            );
    end before each row;


    after statement is
        v_conflicts number;
    begin
        for i in 1 .. v_count loop

            select count(*)
            into v_conflicts
            from trips a
            join trips b
              on a.trip_id <> b.trip_id
             and a.status in ('planned', 'dispatched', 'in_transit')
             and b.status in ('planned', 'dispatched', 'in_transit')
             and a.planned_departure <
                 nvl(b.planned_arrival, b.planned_departure + interval '1' hour)
             and nvl(a.planned_arrival,
                     a.planned_departure + interval '1' hour)
                 > b.planned_departure
            where a.trip_id = v_trip_ids(i)
              and (
                    a.driver_id = b.driver_id
                 or a.vehicle_id = b.vehicle_id
                 or (a.trailer_id is not null
                     and a.trailer_id = b.trailer_id)
              );

            if v_conflicts > 0 then
                raise_application_error(
                    -20108,
                    'Driver, vehicle or trailer has an overlapping trip.'
                );
            end if;

        end loop;
    end after statement;

end trg_validate_trip;
/

-- verification copilation
select trigger_name, status
from user_triggers
where trigger_name = 'TRG_VALIDATE_TRIP';

