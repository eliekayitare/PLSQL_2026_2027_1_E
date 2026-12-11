create or replace view vw_delayed_trips as
select
    t.trip_id,
    s.reference_no,
    t.driver_id,
    t.vehicle_id,
    t.planned_departure,
    t.planned_arrival,
    t.actual_departure,
    t.actual_arrival,
    t.status
from trips t
join shipments s
  on s.shipment_id = t.shipment_id
where t.status = 'delayed'
   or (
       t.planned_arrival < systimestamp
       and t.actual_arrival is null
       and t.status in ('dispatched', 'in_transit')
   );