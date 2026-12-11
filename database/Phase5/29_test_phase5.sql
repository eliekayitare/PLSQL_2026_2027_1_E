set serveroutput on;

select * from vw_delayed_trips;

select * from vw_fuel_efficiency;

select * from vw_trip_costs;

select * from vw_outstanding_invoices;

select
    trigger_name,
    table_name,
    status
from user_triggers
where trigger_name like 'TRG_%'
order by table_name, trigger_name;

select
    object_name,
    object_type,
    status
from user_objects
where object_type = 'VIEW'
  and object_name in (
      'VW_DELAYED_TRIPS',
      'VW_FUEL_EFFICIENCY',
      'VW_TRIP_COSTS',
      'VW_OUTSTANDING_INVOICES'
  )
order by object_name;

select
    name,
    type,
    line,
    position,
    text
from user_errors
order by name, sequence;

select
    table_name,
    action_type,
    count(*) as total_actions
from audit_log
group by table_name, action_type
order by table_name, action_type;

select count(*) as delayed_trips
from vw_delayed_trips;

select count(*) as fuel_records
from vw_fuel_efficiency;

select count(*) as trip_cost_records
from vw_trip_costs;

select count(*) as outstanding_invoices
from vw_outstanding_invoices;

declare
    v_fuel_id number;
begin
    select min(fuel_id)
    into v_fuel_id
    from fuel_logs;

    if v_fuel_id is null then
        dbms_output.put_line('No fuel record available for testing.');
    else
        update fuel_logs
        set liters = 0
        where fuel_id = v_fuel_id;
    end if;

exception
    when others then
        dbms_output.put_line('Expected validation error: ' || sqlerrm);
end;
/

declare
    v_expense_id number;
begin
    select min(expense_id)
    into v_expense_id
    from expense_claims;

    if v_expense_id is null then
        dbms_output.put_line('No expense record available for testing.');
    else
        update expense_claims
        set amount = 0
        where expense_id = v_expense_id;
    end if;

exception
    when others then
        dbms_output.put_line('Expected validation error: ' || sqlerrm);
end;
/

declare
    v_shipment_id number;
begin
    select min(shipment_id)
    into v_shipment_id
    from shipments;

    if v_shipment_id is null then
        dbms_output.put_line('No shipment record available for testing.');
    else
        update shipments
        set status = 'invalid_status'
        where shipment_id = v_shipment_id;
    end if;

exception
    when others then
        dbms_output.put_line('Expected validation error: ' || sqlerrm);
end;
/

declare
    v_shipment_id number;
    v_trip_id number;
begin
    select shipment_id, trip_id
    into v_shipment_id, v_trip_id
    from trips
    where rownum = 1;

    insert into shipment_events (
        shipment_id,
        trip_id,
        event_status,
        event_time,
        proof_ref
    ) values (
        v_shipment_id,
        v_trip_id,
        'delivered',
        systimestamp,
        null
    );

exception
    when others then
        dbms_output.put_line('Expected validation error: ' || sqlerrm);
end;
/

declare
    v_trip_id number;
begin
    select min(trip_id)
    into v_trip_id
    from trips
    where status = 'completed';

    if v_trip_id is null then
        dbms_output.put_line('No completed trip available for testing.');
    else
        update trips
        set planned_departure = planned_departure
        where trip_id = v_trip_id;
    end if;

exception
    when others then
        dbms_output.put_line('Expected protection error: ' || sqlerrm);
end;
/

