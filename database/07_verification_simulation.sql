
-- verify all major records simulation
select 'users' as table_name, count(*) as total
from app_users
union all
select 'drivers', count(*) from drivers
union all
select 'vehicles', count(*) from vehicles
union all
select 'trailers', count(*) from trailers
union all
select 'customers', count(*) from customers
union all
select 'routes', count(*) from routes
union all
select 'shipments', count(*) from shipments
union all
select 'trips', count(*) from trips
union all
select 'fuel_logs', count(*) from fuel_logs
union all
select 'expense_claims', count(*) from expense_claims
union all
select 'maintenance_records', count(*) from maintenance_records
union all
select 'invoices', count(*) from invoices
union all
select 'payments', count(*) from payments
union all
select 'shipment_events', count(*) from shipment_events;

-- Verify shipment statuses
select status, count(*) as total
from shipments
group by status
order by status;

-- Verify trip statuses
select status, count(*) as total
from trips
group by status
order by status;

-- Verify customer invoices
select status,
count(*) as invoice_count,
round(sum(total_amount), 2) as total_amount
from invoices
group by status;

-- Verify fuel consumption
select
round(sum(liters), 2) as total_fuel_liters,
round(sum(cost), 2) as total_fuel_cost
from fuel_logs;

-- Verify maintenance expenditure
select
round(sum(cost), 2) as total_maintenance_cost,
round(sum(downtime_hours), 2) as total_downtime_hours
from maintenance_records;

-- Verify shipment-to-customer relationships
select s.reference_no, c.customer_name, s.weight_tons, s.status
from shipments s join customers c on s.customer_id = c.customer_id
fetch first 15 rows only;

--
