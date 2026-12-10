
-- Verification of query in phase 3
select 'app_users' as table_name, count(*) as total_records from app_users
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
select 'invoices', count(*) from invoices
union all
select 'fuel_logs', count(*) from fuel_logs
union all
select 'expense_claims', count(*) from expense_claims
union all
select 'maintenance_records', count(*) from maintenance_records
order by 1;
