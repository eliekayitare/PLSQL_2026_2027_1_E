set serveroutput on;
-- Create application User and drivers

declare
    v_user_id number;
begin
    -- system staff
    for r in (
        select 'admin01' username, 'admin01@tmk.test' email,
               'admin' role from dual
        union all
        select 'fleet01', 'fleet01@tmk.test',
               'fleet_manager' from dual
        union all
        select 'cargo01', 'cargo01@tmk.test',
               'cargo_officer' from dual
        union all
        select 'cashier01', 'cashier01@tmk.test',
               'cashier' from dual
    ) loop
        insert into app_users (
            username, email, password_hash, role
        ) values (
            r.username, r.email,
            'scrypt:32768:8:1$iSZt7EBPv7tcAwQx$0a1b09dcc8bf2e242638d6f5462b1919ace05ac4c0c0c18028d700b255fb956d02b28f726c9829f773da3f58c9dc0cb6f20906988fe6ca15fdc8837fb1146fcf',
            r.role
        );
    end loop;

    -- 25 fictional drivers
    for i in 1..25 loop
        insert into app_users (
            username, email, password_hash, role
        ) values (
            'driver' || lpad(i, 2, '0'),
            'driver' || lpad(i, 2, '0') || '@tmk.test',
            'scrypt:32768:8:1$iSZt7EBPv7tcAwQx$0a1b09dcc8bf2e242638d6f5462b1919ace05ac4c0c0c18028d700b255fb956d02b28f726c9829f773da3f58c9dc0cb6f20906988fe6ca15fdc8837fb1146fcf',
            'driver'
        )
        returning user_id into v_user_id;

        insert into drivers (
            user_id, license_no, license_class,
            license_expiry, qualification_status, phone
        ) values (
            v_user_id,
            'SIM-LIC-' || lpad(i, 4, '0'),
            'C',
            add_months(trunc(sysdate), 12 + i),
            'active',
            '+243810000' || lpad(i, 3, '0')
        );
    end loop;

    dbms_output.put_line('system staff created: 4');
    dbms_output.put_line('simulated drivers created: 25');

    commit;
exception
    when others then
        rollback;
        dbms_output.put_line(sqlerrm);
        raise;
end;
/

-- Generate 30 vehicles and 15 trailers

begin
    -- 30 fictional vehicles
    for i in 1..30 loop
        insert into vehicles (
            plate_no, make, model, capacity_tons,
            status, odometer_km
        ) values (
            'SIM-TRK-' || lpad(i, 3, '0'),
            case mod(i, 4)
                when 0 then 'Mercedes-Benz'
                when 1 then 'Volvo'
                when 2 then 'MAN'
                else 'Scania'
            end,
            'Freight Truck',
            10 + mod(i, 5) * 5,
            case
                when mod(i, 10) = 0 then 'maintenance'
                else 'available'
            end,
            50000 + i * 1250
        );
    end loop;

    -- 15 fictional trailers
    for i in 1..15 loop
        insert into trailers (
            plate_no, capacity_tons, status
        ) values (
            'SIM-TRL-' || lpad(i, 3, '0'),
            20 + mod(i, 4) * 5,
            case
                when mod(i, 7) = 0 then 'maintenance'
                else 'available'
            end
        );
    end loop;

    dbms_output.put_line('vehicles created: 30');
    dbms_output.put_line('trailers created: 15');

    commit;
exception
    when others then
        rollback;
        dbms_output.put_line(sqlerrm);
        raise;
end;
/

-- Generate 20 customers

begin
    for i in 1..20 loop
        insert into customers (
            customer_name, phone, email, address
        ) values (
            'TMK Test Customer ' || lpad(i, 2, '0'),
            '+243990000' || lpad(i, 3, '0'),
            'customer' || i || '@example.test',
            case mod(i, 4)
                when 0 then 'Goma, DRC'
                when 1 then 'Bukavu, DRC'
                when 2 then 'Beni, DRC'
                else 'Butembo, DRC'
            end
        );
    end loop;

    dbms_output.put_line('customers created: 20');
    commit;
exception
    when others then
        rollback;
        raise;
end;
/

-- Generate 8 transports route

begin
    insert into routes (
        route_name, origin, destination,
        planned_distance_km, estimated_hours, status
    ) values (
        'goma-bukavu', 'Goma', 'Bukavu', 105, 4, 'active'
    );

    insert into routes values (
        default, 'goma-butembo', 'Goma', 'Butembo',
        280, 9, 'active'
    );

    insert into routes values (
        default, 'goma-beni', 'Goma', 'Beni',
        350, 11, 'active'
    );

    insert into routes values (
        default, 'goma-rutshuru', 'Goma', 'Rutshuru',
        75, 3, 'active'
    );

    insert into routes values (
        default, 'goma-sake', 'Goma', 'Sake',
        27, 1, 'active'
    );

    insert into routes values (
        default, 'bukavu-uvira', 'Bukavu', 'Uvira',
        125, 5, 'active'
    );

    insert into routes values (
        default, 'goma-kisangani', 'Goma', 'Kisangani',
        720, 24, 'active'
    );

    insert into routes values (
        default, 'goma-bunia', 'Goma', 'Bunia',
        450, 15, 'active'
    );

    dbms_output.put_line('routes created: 8');
    commit;
end;
/



