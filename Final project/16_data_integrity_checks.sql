
set serveroutput on;

declare
    v_count number;
begin
    dbms_output.put_line('======================================');
    dbms_output.put_line('digital queue management system');
    dbms_output.put_line('data integrity checks');
    dbms_output.put_line('======================================');

    ------------------------------------------------------------
    -- test 1: patients without appointments
    ------------------------------------------------------------
    select count(*)
    into v_count
    from patients p
    where not exists (
        select 1
        from appointments a
        where a.patient_id = p.patient_id
    );

    dbms_output.put_line(
        'patients without appointments: ' || v_count
    );

    ------------------------------------------------------------
    -- test 2: past confirmed appointments without tickets
    ------------------------------------------------------------
    select count(*)
    into v_count
    from appointments a
    where a.appointment_status = 'confirmed'
      and a.appointment_date < systimestamp
      and not exists (
          select 1
          from queue_tickets q
          where q.appointment_id = a.appointment_id
      );

    dbms_output.put_line(
        'past confirmed appointments without tickets: ' || v_count
    );

    ------------------------------------------------------------
    -- test 3: queue tickets without history
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets q
    where not exists (
        select 1
        from queue_history h
        where h.queue_id = q.queue_id
    );

    dbms_output.put_line(
        'queue tickets without history: ' || v_count
    );

    ------------------------------------------------------------
    -- test 4: duplicate appointment tickets
    ------------------------------------------------------------
    select count(*)
    into v_count
    from (
        select appointment_id
        from queue_tickets
        group by appointment_id
        having count(*) > 1
    );

    dbms_output.put_line(
        'appointments with duplicate tickets: ' || v_count
    );

    ------------------------------------------------------------
    -- test 5: invalid staff-user role mappings
    ------------------------------------------------------------
    select count(*)
    into v_count
    from system_users u
    join staff s
        on s.staff_id = u.staff_id
    join roles r
        on r.role_id = u.role_id
    where (r.role_name = 'doctor' and s.job_title <> 'doctor')
       or (r.role_name = 'receptionist'
           and s.job_title <> 'receptionist')
       or (r.role_name = 'department manager'
           and s.job_title <> 'department manager');

    dbms_output.put_line(
        'users with mismatched staff roles: ' || v_count
    );

    ------------------------------------------------------------
    -- test 6: tickets linked to cancelled appointments
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets q
    join appointments a
        on a.appointment_id = q.appointment_id
    where a.appointment_status in ('cancelled', 'no-show');

    dbms_output.put_line(
        'tickets linked to cancelled/no-show appointments: ' || v_count
    );

    ------------------------------------------------------------
    -- test 7: appointments without services
    ------------------------------------------------------------
    select count(*)
    into v_count
    from appointments
    where service_id is null;

    dbms_output.put_line(
        'appointments without services: ' || v_count
    );

    ------------------------------------------------------------
    -- test 8: services assigned to wrong departments
    ------------------------------------------------------------
    select count(*)
    into v_count
    from appointments a
    join services s
        on s.service_id = a.service_id
    where a.department_id <> s.department_id;

    dbms_output.put_line(
        'appointments with services from wrong departments: ' ||
        v_count
    );

    ------------------------------------------------------------
    -- test 9: queue tickets without services
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets
    where service_id is null;

    dbms_output.put_line(
        'queue tickets without services: ' || v_count
    );

    ------------------------------------------------------------
    -- test 10: queue tickets without counters
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets
    where counter_id is null;

    dbms_output.put_line(
        'queue tickets without counters: ' || v_count
    );

    ------------------------------------------------------------
    -- test 11: queue tickets with wrong service departments
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets q
    join appointments a
        on a.appointment_id = q.appointment_id
    join services s
        on s.service_id = q.service_id
    where a.department_id <> s.department_id;

    dbms_output.put_line(
        'queue tickets with services from wrong departments: ' ||
        v_count
    );

    ------------------------------------------------------------
    -- test 12: queue tickets with wrong counter departments
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets q
    join appointments a
        on a.appointment_id = q.appointment_id
    join counters c
        on c.counter_id = q.counter_id
    where a.department_id <> c.department_id;

    dbms_output.put_line(
        'queue tickets with counters from wrong departments: ' ||
        v_count
    );

    ------------------------------------------------------------
    -- test 13: inactive services used by queue tickets
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets q
    join services s
        on s.service_id = q.service_id
    where s.service_status <> 'active';

    dbms_output.put_line(
        'queue tickets using inactive services: ' || v_count
    );

    ------------------------------------------------------------
    -- test 14: inactive counters used by queue tickets
    ------------------------------------------------------------
    select count(*)
    into v_count
    from queue_tickets q
    join counters c
        on c.counter_id = q.counter_id
    where c.counter_status <> 'active';

    dbms_output.put_line(
        'queue tickets using inactive counters: ' || v_count
    );

    dbms_output.put_line('======================================');
    dbms_output.put_line('data integrity checks completed');
    dbms_output.put_line('======================================');

end;
/
