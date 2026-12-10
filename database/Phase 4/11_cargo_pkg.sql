create or replace package cargo_pkg as

    procedure update_shipment_status (
        p_shipment_id in number,
        p_new_status in varchar2,
        p_notes in varchar2
    );

    function get_shipment_status (
        p_shipment_id in number
    ) return varchar2;

end cargo_pkg;
/

create or replace package body cargo_pkg as

    procedure update_shipment_status (
        p_shipment_id in number,
        p_new_status in varchar2,
        p_notes in varchar2
    ) is
        v_old_status varchar2(20);
        v_trip_id number;
        v_valid number := 0;
    begin
        select status
        into v_old_status
        from shipments
        where shipment_id = p_shipment_id
        for update;

        if (v_old_status = 'created'
            and p_new_status = 'loaded')
        or (v_old_status = 'loaded'
            and p_new_status = 'dispatched')
        or (v_old_status = 'dispatched'
            and p_new_status = 'in_transit')
        or (v_old_status = 'in_transit'
            and p_new_status = 'delivered') then
            v_valid := 1;
        end if;

        if v_valid = 0 then
            raise_application_error(
                -20020,
                'Invalid shipment status transition.'
            );
        end if;

        select trip_id
        into v_trip_id
        from trips
        where shipment_id = p_shipment_id
          and status <> 'cancelled'
        fetch first 1 row only;

        update shipments
        set status = p_new_status
        where shipment_id = p_shipment_id;

        insert into shipment_events (
            shipment_id,
            trip_id,
            event_status,
            event_time,
            notes
        ) values (
            p_shipment_id,
            v_trip_id,
            p_new_status,
            systimestamp,
            p_notes
        );

        dbms_output.put_line(
            'Shipment status updated to ' || p_new_status
        );

    exception
        when no_data_found then
            raise_application_error(
                -20021,
                'Shipment or associated trip does not exist.'
            );
    end update_shipment_status;


    function get_shipment_status (
        p_shipment_id in number
    ) return varchar2 is
        v_status varchar2(20);
    begin
        select status
        into v_status
        from shipments
        where shipment_id = p_shipment_id;

        return v_status;

    exception
        when no_data_found then
            raise_application_error(
                -20022,
                'Shipment does not exist.'
            );
    end get_shipment_status;

end cargo_pkg;
/