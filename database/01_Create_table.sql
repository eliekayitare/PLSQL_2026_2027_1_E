
-- 1. system users
create table app_users (
    user_id number generated always as identity primary key,
    username varchar2(50) not null unique,
    email varchar2(150) not null unique,
    password_hash varchar2(255) not null,
    role varchar2(30) not null,
    account_status varchar2(15) default 'active' not null,
    created_at timestamp default systimestamp not null,
    constraint ck_user_role check (
        role in ('fleet_manager', 'cargo_officer',
                 'driver', 'admin', 'cashier')
    ),
    constraint ck_user_status check (
        account_status in ('active', 'inactive')
    )
);

-- 2. drivers
create table drivers (
    driver_id number generated always as identity primary key,
    user_id number not null unique,
    license_no varchar2(50) not null unique,
    license_class varchar2(30) not null,
    license_expiry date not null,
    qualification_status varchar2(15) default 'active',
    phone varchar2(30),
    constraint fk_driver_user foreign key (user_id)
        references app_users(user_id),
    constraint ck_driver_status check (
        qualification_status in ('active', 'inactive')
    )
);

-- 3. vehicles
create table vehicles (
    vehicle_id number generated always as identity primary key,
    plate_no varchar2(30) not null unique,
    make varchar2(60),
    model varchar2(60),
    capacity_tons number(10,2) not null,
    status varchar2(20) default 'available' not null,
    odometer_km number(12,2) default 0 not null,
    constraint ck_vehicle_capacity check (capacity_tons > 0),
    constraint ck_vehicle_odometer check (odometer_km >= 0),
    constraint ck_vehicle_status check (
        status in ('available', 'assigned', 'maintenance', 'inactive')
    )
);

-- 4. trailers
create table trailers (
    trailer_id number generated always as identity primary key,
    plate_no varchar2(30) not null unique,
    capacity_tons number(10,2) not null,
    status varchar2(20) default 'available' not null,
    constraint ck_trailer_capacity check (capacity_tons > 0),
    constraint ck_trailer_status check (
        status in ('available', 'assigned', 'maintenance', 'inactive')
    )
);

-- 5. customers
create table customers (
    customer_id number generated always as identity primary key,
    customer_name varchar2(120) not null,
    phone varchar2(30),
    email varchar2(150),
    address varchar2(250),
    created_at timestamp default systimestamp
);

-- 6. road segments
create table road_segments (
    segment_id number generated always as identity primary key,
    source_feature_id varchar2(100) unique,
    road_name varchar2(200),
    road_class varchar2(60),
    surface_type varchar2(60),
    length_km number(12,3),
    speed_kph number(8,2),
    constraint ck_road_length check (length_km > 0),
    constraint ck_road_speed check (speed_kph > 0)
);

-- 7. routes
create table routes (
    route_id number generated always as identity primary key,
    route_name varchar2(120) not null,
    origin varchar2(120) not null,
    destination varchar2(120) not null,
    planned_distance_km number(12,2) not null,
    estimated_hours number(8,2),
    status varchar2(15) default 'active',
    constraint ck_route_distance check (planned_distance_km > 0),
    constraint ck_route_hours check (estimated_hours > 0),
    constraint ck_route_status check (
        status in ('active', 'inactive')
    )
);

-- 8. route segments
create table route_segments (
    route_id number not null,
    segment_id number not null,
    sequence_no number not null,
    constraint pk_route_segments primary key (route_id, sequence_no),
    constraint uq_route_segment unique (route_id, segment_id),
    constraint fk_rs_route foreign key (route_id)
        references routes(route_id),
    constraint fk_rs_segment foreign key (segment_id)
        references road_segments(segment_id),
    constraint ck_rs_sequence check (sequence_no > 0)
);

-- 9. shipments
create table shipments (
    shipment_id number generated always as identity primary key,
    customer_id number not null,
    reference_no varchar2(50) not null unique,
    description varchar2(300),
    cargo_volume_m3 number(12,2),
    weight_tons number(12,2) not null,
    status varchar2(20) default 'created',
    requested_date date default sysdate,
    delivery_deadline date,
    constraint fk_shipment_customer foreign key (customer_id)
        references customers(customer_id),
    constraint ck_shipment_weight check (weight_tons > 0),
    constraint ck_shipment_volume check (
        cargo_volume_m3 is null or cargo_volume_m3 > 0
    ),
    constraint ck_shipment_status check (
        status in ('created', 'loaded', 'dispatched',
                   'in_transit', 'delivered', 'cancelled')
    )
);

-- 10. trips
create table trips (
    trip_id number generated always as identity primary key,
    shipment_id number not null,
    route_id number not null,
    driver_id number not null,
    vehicle_id number not null,
    trailer_id number,
    planned_departure timestamp not null,
    actual_departure timestamp,
    planned_arrival timestamp,
    actual_arrival timestamp,
    start_odo number(12,2),
    end_odo number(12,2),
    status varchar2(20) default 'planned',
    constraint fk_trip_shipment foreign key (shipment_id)
        references shipments(shipment_id),
    constraint fk_trip_route foreign key (route_id)
        references routes(route_id),
    constraint fk_trip_driver foreign key (driver_id)
        references drivers(driver_id),
    constraint fk_trip_vehicle foreign key (vehicle_id)
        references vehicles(vehicle_id),
    constraint fk_trip_trailer foreign key (trailer_id)
        references trailers(trailer_id),
    constraint ck_trip_status check (
        status in ('planned', 'dispatched', 'in_transit',
                   'completed', 'delayed', 'cancelled')
    ),
    constraint ck_trip_odo check (
        start_odo is null or end_odo is null or end_odo >= start_odo
    ),
    constraint ck_trip_dates check (
        planned_arrival is null or
        planned_arrival >= planned_departure
    )
);

-- 11. shipment events
create table shipment_events (
    event_id number generated always as identity primary key,
    shipment_id number not null,
    trip_id number not null,
    event_status varchar2(20) not null,
    event_time timestamp default systimestamp,
    notes varchar2(500),
    proof_ref varchar2(200),
    constraint fk_event_shipment foreign key (shipment_id)
        references shipments(shipment_id),
    constraint fk_event_trip foreign key (trip_id)
        references trips(trip_id),
    constraint ck_event_status check (
        event_status in ('loaded', 'dispatched', 'in_transit',
                         'delivered', 'delayed')
    )
);

-- 12. fuel logs
create table fuel_logs (
    fuel_id number generated always as identity primary key,
    trip_id number not null,
    vehicle_id number not null,
    logged_at timestamp default systimestamp,
    liters number(12,2) not null,
    cost number(14,2) not null,
    odometer_km number(12,2) not null,
    receipt_ref varchar2(100),
    constraint fk_fuel_trip foreign key (trip_id)
        references trips(trip_id),
    constraint fk_fuel_vehicle foreign key (vehicle_id)
        references vehicles(vehicle_id),
    constraint ck_fuel_liters check (liters > 0),
    constraint ck_fuel_cost check (cost > 0),
    constraint ck_fuel_odo check (odometer_km >= 0)
);

-- 13. expense claims
create table expense_claims (
    expense_id number generated always as identity primary key,
    trip_id number not null,
    submitted_by number not null,
    category varchar2(50) not null,
    expense_date date not null,
    amount number(14,2) not null,
    reference_no varchar2(100) not null,
    approval_status varchar2(20) default 'pending',
    approved_by number,
    approved_at timestamp,
    constraint fk_expense_trip foreign key (trip_id)
        references trips(trip_id),
    constraint fk_expense_submitter foreign key (submitted_by)
        references app_users(user_id),
    constraint fk_expense_approver foreign key (approved_by)
        references app_users(user_id),
    constraint ck_expense_amount check (amount > 0),
    constraint ck_expense_status check (
        approval_status in ('pending', 'approved', 'rejected')
    )
);

-- 14. maintenance records
create table maintenance_records (
    maintenance_id number generated always as identity primary key,
    vehicle_id number not null,
    maintenance_date date not null,
    description varchar2(300) not null,
    downtime_hours number(10,2) default 0,
    cost number(14,2) default 0,
    status varchar2(20) default 'scheduled',
    constraint fk_maintenance_vehicle foreign key (vehicle_id)
        references vehicles(vehicle_id),
    constraint ck_maintenance_downtime check (downtime_hours >= 0),
    constraint ck_maintenance_cost check (cost >= 0),
    constraint ck_maintenance_status check (
        status in ('scheduled', 'in_progress', 'completed')
    )
);

-- 15. invoices
create table invoices (
    invoice_id number generated always as identity primary key,
    shipment_id number not null,
    invoice_no varchar2(50) not null unique,
    invoice_date date default sysdate,
    due_date date,
    total_amount number(14,2) not null,
    status varchar2(20) default 'unpaid',
    constraint fk_invoice_shipment foreign key (shipment_id)
        references shipments(shipment_id),
    constraint ck_invoice_amount check (total_amount > 0),
    constraint ck_invoice_status check (
        status in ('unpaid', 'partially_paid', 'paid', 'cancelled')
    )
);

-- 16. payments
create table payments (
    payment_id number generated always as identity primary key,
    invoice_id number not null,
    payment_date date default sysdate,
    amount number(14,2) not null,
    payment_ref varchar2(100) not null unique,
    constraint fk_payment_invoice foreign key (invoice_id)
        references invoices(invoice_id),
    constraint ck_payment_amount check (amount > 0)
);

-- 17. audit history
create table audit_log (
    audit_id number generated always as identity primary key,
    table_name varchar2(100) not null,
    record_id number not null,
    action_type varchar2(20) not null,
    old_values clob,
    new_values clob,
    changed_by number,
    changed_at timestamp default systimestamp,
    constraint fk_audit_user foreign key (changed_by)
        references app_users(user_id),
    constraint ck_audit_action check (
        action_type in ('insert', 'update', 'delete')
    )
);

-- 18. notifications
create table notifications (
    notification_id number generated always as identity primary key,
    user_id number not null,
    title varchar2(150) not null,
    message varchar2(500) not null,
    created_at timestamp default systimestamp,
    is_read char(1) default 'n',
    constraint fk_notification_user foreign key (user_id)
        references app_users(user_id),
    constraint ck_notification_read check (is_read in ('y', 'n'))
);

-- Checking Foreign key
select
    table_name,
    constraint_name,
    r_constraint_name
from user_constraints
where constraint_type = 'R'
order by table_name;