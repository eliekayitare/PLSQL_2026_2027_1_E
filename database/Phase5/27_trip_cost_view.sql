create or replace view vw_trip_costs as
select
    t.trip_id,
    t.vehicle_id,
    t.route_id,
    nvl(f.fuel_cost, 0) as fuel_cost,
    nvl(e.expense_cost, 0) as expense_cost,
    nvl(f.fuel_cost, 0) +
    nvl(e.expense_cost, 0) as total_trip_cost,
    case
        when t.end_odo > t.start_odo then
            round(
                (
                    nvl(f.fuel_cost, 0) +
                    nvl(e.expense_cost, 0)
                ) / (t.end_odo - t.start_odo),
                2
            )
        else null
    end as cost_per_km
from trips t
left join (
    select trip_id, sum(cost) as fuel_cost
    from fuel_logs
    group by trip_id
) f
  on f.trip_id = t.trip_id
left join (
    select trip_id, sum(amount) as expense_cost
    from expense_claims
    where approval_status = 'approved'
    group by trip_id
) e
  on e.trip_id = t.trip_id;