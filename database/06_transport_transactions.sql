set serveroutput on;

-- Generate shipments, trips and financial transactions
declare
    v_customer number;
    v_driver number;
    v_user number;
    v_vehicle number;
    v_trailer number;
    v_route number;
    v_shipment number;
    v_trip number;
    v_invoice number;
    v_weight number;
    v_distance number;
    v_status varchar2(20);
    v_trip_status varchar2(20);
    v_departure timestamp;
    v_arrival timestamp;
begin
    for i in 1..50 loop

        -- select a customer
        select customer_id into v_customer
        from (
            select customer_id,
                   row_number() over(order by customer_id) rn
            from customers
        )
        where rn = mod(i - 1, 20) + 1;

        -- select a driver and its user account
        select driver_id, user_id
        into v_driver, v_user
        from (
            select driver_id, user_id,
                   row_number() over(order by driver_id) rn
            from drivers
        )
        where rn = mod(i - 1, 25) + 1;

        -- select a vehicle
        select vehicle_id into v_vehicle
        from (
            select vehicle_id,
                   row_number() over(order by vehicle_id) rn
            from vehicles
        )
        where rn = mod(i - 1, 30) + 1;

        -- select an available trailer
        select trailer_id into v_trailer
        from (
            select trailer_id,
                   row_number() over(order by trailer_id) rn
            from trailers
        )
        where rn = mod(i - 1, 15) + 1;

        -- select a route
        select route_id, planned_distance_km
        into v_route, v_distance
        from (
            select route_id, planned_distance_km,
                   row_number() over(order by route_id) rn
            from routes
        )
        where rn = mod(i - 1, 8) + 1;

        v_weight := 5 + mod(i, 10);

        -- create shipment
        v_status :=
            case mod(i, 5)
                when 0 then 'cancelled'
                when 1 then 'created'
                when 2 then 'loaded'
                when 3 then 'in_transit'
                else 'delivered'
            end;

        insert into shipments (
            customer_id, reference_no, description,
            weight_tons, status, requested_date,
            delivery_deadline
        ) values (
            v_customer,
            'SIM-SHP-' || lpad(i, 4, '0'),
            'Simulated commercial cargo ' || i,
            v_weight,
            v_status,
            trunc(sysdate) - mod(i, 60),
            trunc(sysdate) - mod(i, 60) + 5
        )
        returning shipment_id into v_shipment;

        -- create trip status
        v_trip_status :=
            case mod(i, 5)
                when 0 then 'cancelled'
                when 1 then 'planned'
                when 2 then 'dispatched'
                when 3 then 'in_transit'
                else 'completed'
            end;

        v_departure :=
            cast(trunc(sysdate) - mod(i, 60) as timestamp)
            + numtodsinterval(8, 'hour');

        v_arrival := v_departure
            + numtodsinterval(4 + mod(i, 10), 'hour');

        insert into trips (
            shipment_id, route_id, driver_id,
            vehicle_id, trailer_id,
            planned_departure, actual_departure,
            planned_arrival, actual_arrival,
            start_odo, end_odo, status
        ) values (
            v_shipment, v_route, v_driver,
            v_vehicle, v_trailer,
            v_departure,
            case when v_trip_status in
                ('dispatched', 'in_transit', 'completed')
                then v_departure end,
            v_arrival,
            case when v_trip_status = 'completed'
                then v_arrival end,
            50000 + i * 1000,
            case when v_trip_status = 'completed'
                then 50000 + i * 1000 + v_distance end,
            v_trip_status
        )
        returning trip_id into v_trip;

        -- fuel record for non-cancelled trips
        if v_trip_status <> 'cancelled' then
            insert into fuel_logs (
                trip_id, vehicle_id, liters,
                cost, odometer_km, receipt_ref
            ) values (
                v_trip, v_vehicle,
                30 + mod(i, 40),
                (30 + mod(i, 40)) * 1.45,
                50000 + i * 1000,
                'SIM-FUEL-' || i
            );

            -- expense claim
            insert into expense_claims (
                trip_id, submitted_by, category,
                expense_date, amount, reference_no,
                approval_status
            ) values (
                v_trip, v_user,
                case mod(i, 3)
                    when 0 then 'toll'
                    when 1 then 'food'
                    else 'loading'
                end,
                trunc(sysdate) - mod(i, 60),
                20 + mod(i, 100),
                'SIM-EXP-' || i,
                case mod(i, 3)
                    when 0 then 'approved'
                    when 1 then 'pending'
                    else 'rejected'
                end
            );

            -- shipment tracking
            insert into shipment_events (
                shipment_id, trip_id,
                event_status, notes, proof_ref
            ) values (
                v_shipment, v_trip,
                case v_trip_status
                    when 'completed' then 'delivered'
                    when 'in_transit' then 'in_transit'
                    when 'dispatched' then 'dispatched'
                    else 'loaded'
                end,
                'Simulated shipment event',
                case when v_trip_status = 'completed'
                    then 'SIM-POD-' || i end
            );
        end if;

        -- invoice
        insert into invoices (
            shipment_id, invoice_no,
            invoice_date, due_date,
            total_amount, status
        ) values (
            v_shipment,
            'SIM-INV-' || lpad(i, 4, '0'),
            trunc(sysdate) - mod(i, 60),
            trunc(sysdate) - mod(i, 60) + 30,
            500 + mod(i, 1500),
            case mod(i, 3)
                when 0 then 'unpaid'
                when 1 then 'partially_paid'
                else 'paid'
            end
        )
        returning invoice_id into v_invoice;

        -- payment for selected invoices
        if mod(i, 3) = 1 then
            insert into payments (
                invoice_id, amount, payment_ref
            ) values (
                v_invoice, 200 + mod(i, 100),
                'SIM-PAY-' || i
            );
        elsif mod(i, 3) = 2 then
            insert into payments (
                invoice_id, amount, payment_ref
            ) values (
                v_invoice,
                500 + mod(i, 1500),
                'SIM-PAY-' || i
            );
        end if;

    end loop;

    dbms_output.put_line('shipments created: 50');
    dbms_output.put_line('trips created: 50');
    dbms_output.put_line('invoices created: 50');
    dbms_output.put_line('transport transactions generated');

    commit;
exception
    when others then
        rollback;
        dbms_output.put_line('generation failed: ' || sqlerrm);
        raise;
end;
/

-- Generate maintenance records

begin
    for i in 1..20 loop
        insert into maintenance_records (
            vehicle_id,
            maintenance_date,
            description,
            downtime_hours,
            cost,
            status
        )
        select
            vehicle_id,
            trunc(sysdate) - mod(i, 90),
            case mod(i, 4)
                when 0 then 'engine inspection'
                when 1 then 'brake system repair'
                when 2 then 'oil and filter replacement'
                else 'tyre replacement'
            end,
            2 + mod(i, 12),
            50 + mod(i, 500),
            case
                when mod(i, 3) = 0 then 'completed'
                when mod(i, 3) = 1 then 'scheduled'
                else 'in_progress'
            end
        from (
            select vehicle_id,
                   row_number() over(order by vehicle_id) rn
            from vehicles
        )
        where rn = mod(i - 1, 30) + 1;
    end loop;

    dbms_output.put_line('maintenance records created: 20');
    commit;
exception
    when others then
        rollback;
        raise;
end;
/

