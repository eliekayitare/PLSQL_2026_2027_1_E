set serveroutput on;

declare
    type vehicle_id_list is table of vehicles.vehicle_id%type;

    v_vehicle_ids vehicle_id_list;
begin
    select vehicle_id
    bulk collect into v_vehicle_ids
    from vehicles
    where status = 'maintenance';

    dbms_output.put_line(
        'Vehicles requiring maintenance: ' || v_vehicle_ids.count
    );

    for i in 1 .. v_vehicle_ids.count loop
        dbms_output.put_line(
            'Vehicle ID: ' || v_vehicle_ids(i)
        );
    end loop;
end;
/


-- Bulk collection

declare
    type invoice_id_list is table of invoices.invoice_id%type;

    v_invoice_ids invoice_id_list;
begin
    select invoice_id
    bulk collect into v_invoice_ids
    from invoices
    where status in ('unpaid', 'partially_paid');

    dbms_output.put_line(
        'Outstanding invoices: ' || v_invoice_ids.count
    );

    for i in 1 .. v_invoice_ids.count loop
        dbms_output.put_line(
            'Invoice ID: ' || v_invoice_ids(i)
        );
    end loop;
end;
/