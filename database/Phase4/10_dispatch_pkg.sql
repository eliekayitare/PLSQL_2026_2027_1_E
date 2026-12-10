create or replace package dispatch_pkg as

    procedure dispatch_trip (
        p_trip_id in number
    );

    procedure check_driver_schedule (
        p_driver_id in number,
        p_departure in timestamp,
        p_arrival in timestamp
    );

end dispatch_pkg;
/

create or replace package body dispatch_pkg as

    procedure check_driver_schedule (
        p_driver_id in number,
        p_departure in timestamp,
        p_arrival in timestamp
    ) is
        v_count number;
    begin
        if p_arrival <= p_departure then
            raise_application_error(
                -20010,
                'Arrival must be later than departure.'
            );
        end if;

        select count(*)
        into v_count
        from trips
        where driver_id = p_driver_id
          and status in ('planned', 'dispatched', 'in_transit')
          and planned_departure < p_arrival
          and planned_arrival > p_departure;

        if v_count > 0 then
            raise_application_error(
                -20011,
                'Driver already has an overlapping trip.'
            );
        end if;

    end check_driver_schedule;


    procedure dispatch_trip (
        p_trip_id in number
    ) is
        v_driver_id number;
        v_vehicle_id number;
        v_weight number;
        v_departure timestamp;
        v_arrival timestamp;
        v_status varchar2(20);
    begin
        select t.driver_id,
               t.vehicle_id,
               s.weight_tons,
               t.planned_departure,
               t.planned_arrival,
               t.status
        into v_driver_id,
             v_vehicle_id,
             v_weight,
             v_departure,
             v_arrival,
             v_status
        from trips t
        join shipments s
          on s.shipment_id = t.shipment_id
        where t.trip_id = p_trip_id
        for update of t.status;

        if v_status <> 'planned' then
            raise_application_error(
                -20012,
                'Only planned trips can be dispatched.'
            );
        end if;

        fleet_pkg.validate_driver(v_driver_id);

        fleet_pkg.validate_vehicle(
            v_vehicle_id,
            v_weight
        );

        check_driver_schedule(
            v_driver_id,
            v_departure,
            v_arrival
        );

        update trips
        set status = 'dispatched',
            actual_departure = systimestamp
        where trip_id = p_trip_id;

        update vehicles
        set status = 'assigned'
        where vehicle_id = v_vehicle_id;

        dbms_output.put_line(
            'Trip ' || p_trip_id || ' dispatched successfully.'
        );

    exception
        when no_data_found then
            raise_application_error(
                -20013,
                'Trip does not exist.'
            );
    end dispatch_trip;

end dispatch_pkg;
/