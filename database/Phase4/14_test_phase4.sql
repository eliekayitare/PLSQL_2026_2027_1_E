set serveroutput on;

-- Check compilation error
select name, type, line, position, text
from user_errors
where name in (
    'FLEET_PKG',
    'DISPATCH_PKG',
    'CARGO_PKG',
    'FINANCE_PKG'
)
order by name, sequence;

-- Test vehicle capacity
declare
    v_capacity number;
begin
    select vehicle_id
    into v_capacity
    from vehicles
    where status = 'available'
    fetch first 1 row only;

    dbms_output.put_line(
        'Vehicle capacity: ' ||
        fleet_pkg.get_vehicle_capacity(v_capacity)
    );
end;
/

-- Test available vehicles
begin
    fleet_pkg.show_available_vehicles;
end;
/

-- Test shipment status retrieval
declare
    v_shipment_id number;
begin
    select shipment_id
    into v_shipment_id
    from shipments
    fetch first 1 row only;

    dbms_output.put_line(
        'Current shipment status: ' ||
        cargo_pkg.get_shipment_status(v_shipment_id)
    );
end;
/

-- Test invoice balance
declare
    v_invoice_id number;
    v_balance number;
begin
    select invoice_id
    into v_invoice_id
    from invoices
    fetch first 1 row only;

    v_balance := finance_pkg.get_invoice_balance(v_invoice_id);

    dbms_output.put_line(
        'Outstanding balance: ' || v_balance
    );
end;
/

-- Check invalid vehicle validation
begin
    fleet_pkg.validate_vehicle(
        p_vehicle_id => -1,
        p_weight_tons => 10
    );
exception
    when others then
        dbms_output.put_line(sqlerrm);
end;
/

-- Verify the final data state
select object_name, object_type, status
from user_objects
where object_name in (
    'FLEET_PKG',
    'DISPATCH_PKG',
    'CARGO_PKG',
    'FINANCE_PKG'
)
order by object_type, object_name;

select name, type, text
from user_errors
order by name, sequence;

