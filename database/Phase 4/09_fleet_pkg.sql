create or replace package fleet_pkg as

    procedure validate_driver (
        p_driver_id in number
    );

    procedure validate_vehicle (
        p_vehicle_id in number,
        p_weight_tons in number
    );

    function get_vehicle_capacity (
        p_vehicle_id in number
    ) return number;

    procedure show_available_vehicles;

end fleet_pkg;
/

create or replace package body fleet_pkg as

    procedure validate_driver (
        p_driver_id in number
    ) is
        v_license_expiry date;
        v_status varchar2(20);
    begin
        select license_expiry, qualification_status
        into v_license_expiry, v_status
        from drivers
        where driver_id = p_driver_id;

        if v_status <> 'active' then
            raise_application_error(
                -20001,
                'Driver is not active.'
            );
        end if;

        if v_license_expiry < trunc(sysdate) then
            raise_application_error(
                -20002,
                'Driver licence has expired.'
            );
        end if;

        dbms_output.put_line('Driver validation successful.');

    exception
        when no_data_found then
            raise_application_error(
                -20003,
                'Driver does not exist.'
            );
    end validate_driver;


    procedure validate_vehicle (
        p_vehicle_id in number,
        p_weight_tons in number
    ) is
        v_capacity number;
        v_status varchar2(20);
    begin
        select capacity_tons, status
        into v_capacity, v_status
        from vehicles
        where vehicle_id = p_vehicle_id;

        if v_status <> 'available' then
            raise_application_error(
                -20004,
                'Vehicle is not available.'
            );
        end if;

        if p_weight_tons <= 0 then
            raise_application_error(
                -20005,
                'Cargo weight must be positive.'
            );
        end if;

        if p_weight_tons > v_capacity then
            raise_application_error(
                -20006,
                'Cargo weight exceeds vehicle capacity.'
            );
        end if;

        dbms_output.put_line('Vehicle validation successful.');

    exception
        when no_data_found then
            raise_application_error(
                -20007,
                'Vehicle does not exist.'
            );
    end validate_vehicle;


    function get_vehicle_capacity (
        p_vehicle_id in number
    ) return number is
        v_capacity number;
    begin
        select capacity_tons
        into v_capacity
        from vehicles
        where vehicle_id = p_vehicle_id;

        return v_capacity;

    exception
        when no_data_found then
            raise_application_error(
                -20008,
                'Vehicle does not exist.'
            );
    end get_vehicle_capacity;


    procedure show_available_vehicles is
    begin
        for v in (
            select vehicle_id, plate_no, capacity_tons
            from vehicles
            where status = 'available'
            order by vehicle_id
        ) loop
            dbms_output.put_line(
                'Vehicle: ' || v.plate_no ||
                ' | Capacity: ' || v.capacity_tons || ' tons'
            );
        end loop;
    end show_available_vehicles;

end fleet_pkg;
/

