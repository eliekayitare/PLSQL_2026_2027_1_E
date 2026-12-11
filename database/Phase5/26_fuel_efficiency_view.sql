create or replace view vw_fuel_efficiency as
select
    t.trip_id,
    t.vehicle_id,
    sum(f.liters) as total_liters,
    max(t.end_odo) - min(t.start_odo) as distance_km,
    case
        when max(t.end_odo) > min(t.start_odo)
        then round(
            sum(f.liters) /
            (max(t.end_odo) - min(t.start_odo)),
            2
        )
        else null
    end as liters_per_km
from trips t
join fuel_logs f
  on f.trip_id = t.trip_id
group by t.trip_id, t.vehicle_id;