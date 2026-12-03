insert into appointments (
    appointment_id,
    patient_id,
    staff_id,
    department_id,
    appointment_date,
    booking_date,
    appointment_status
)
values (
    1010,
    4,
    101,
    1,
    cast(systimestamp + interval '1' hour as timestamp),
    systimestamp,
    'confirmed'
);

commit;

set serveroutput on;

declare
    v_queue_id     queue_tickets.queue_id%type;
    v_queue_number queue_tickets.queue_number%type;
begin
    queue_pkg.check_in_patient(
        p_appointment_id => 1010,
        p_staff_id       => 106,
        p_queue_id       => v_queue_id,
        p_queue_number   => v_queue_number
    );

    dbms_output.put_line('patient checked in successfully.');
    dbms_output.put_line('queue id: ' || v_queue_id);
    dbms_output.put_line('queue number: ' || v_queue_number);

    commit;
end;
/
select
    q.queue_id,
    q.appointment_id,
    q.queue_number,
    q.queue_status,
    h.action_type,
    h.action_time
from queue_tickets q
join queue_history h
    on h.queue_id = q.queue_id
where q.appointment_id = 1010
order by h.action_time;

update appointments
set appointment_date = cast(systimestamp as timestamp)
where appointment_id = 1010;

commit;

set serveroutput on;

declare
    v_queue_id queue_tickets.queue_id%type;
begin
    queue_pkg.call_next_patient(
        p_doctor_id => 101,
        p_queue_id  => v_queue_id
    );

    dbms_output.put_line('patient called successfully.');
    dbms_output.put_line('queue id: ' || v_queue_id);

    commit;
end;
/


select
    q.queue_id,
    q.queue_number,
    q.queue_status,
    h.action_type,
    h.staff_id,
    h.action_time
from queue_tickets q
join queue_history h
    on h.queue_id = q.queue_id
where q.queue_id = 6
order by h.action_time;

set serveroutput on;

begin
    queue_pkg.start_service(
        p_queue_id => 6,
        p_staff_id => 101
    );

    dbms_output.put_line('service started successfully.');

    commit;
end;
/
select
    q.queue_id,
    q.queue_number,
    q.queue_status,
    h.action_type,
    h.staff_id,
    h.action_time
from queue_tickets q
join queue_history h
    on q.queue_id = h.queue_id
where q.queue_id = 6
order by h.action_time;

set serveroutput on;

begin
    queue_pkg.complete_service(
        p_queue_id => 6,
        p_staff_id => 101
    );

    dbms_output.put_line('service completed successfully.');

    commit;
end;
/
select
    q.queue_id,
    q.queue_number,
    q.queue_status,
    h.action_type,
    h.staff_id,
    h.action_time
from queue_tickets q
join queue_history h
    on q.queue_id = h.queue_id
where q.queue_id = 6
order by h.action_time;

insert into appointments (
    appointment_id,
    patient_id,
    staff_id,
    department_id,
    appointment_date,
    booking_date,
    appointment_status
)
values (
    1011,
    1,
    101,
    1,
    cast(systimestamp + interval '30' minute as timestamp),
    systimestamp,
    'confirmed'
);

commit;

set serveroutput on;

declare
    v_queue_id queue_tickets.queue_id%type;
    v_queue_number queue_tickets.queue_number%type;
begin
    queue_pkg.check_in_patient(
        p_appointment_id => 1011,
        p_staff_id       => 106,
        p_queue_id       => v_queue_id,
        p_queue_number   => v_queue_number
    );

    dbms_output.put_line('queue id: ' || v_queue_id);
    dbms_output.put_line('queue number: ' || v_queue_number);

    commit;
end;
/

set serveroutput on;

declare
    v_queue_id queue_tickets.queue_id%type;
begin
    queue_pkg.call_next_patient(
        p_doctor_id => 101,
        p_queue_id  => v_queue_id
    );

    dbms_output.put_line('queue id called: ' || v_queue_id);

    commit;
end;
/

select
    q.queue_id,
    q.queue_number,
    q.queue_status,
    a.appointment_date,
    h.action_type,
    h.action_time
from queue_tickets q
join appointments a
    on q.appointment_id = a.appointment_id
join queue_history h
    on q.queue_id = h.queue_id
where q.queue_id = 7
order by h.action_time;

set serveroutput on;

declare
    v_queue_id queue_tickets.queue_id%type;
begin
    queue_pkg.call_next_patient(
        p_doctor_id => 101,
        p_queue_id  => v_queue_id
    );

    dbms_output.put_line(
        'patient called successfully. queue id: ' || v_queue_id
    );

    commit;
end;
/

select
    q.queue_id,
    q.queue_number,
    q.queue_status,
    h.action_type,
    h.action_time
from queue_tickets q
join queue_history h
    on q.queue_id = h.queue_id
where q.queue_id = 7
order by h.action_time;

set serveroutput on;

declare
    v_queue_id queue_tickets.queue_id%type;
begin
    queue_pkg.call_next_patient(
        p_doctor_id => 106,
        p_queue_id  => v_queue_id
    );

    dbms_output.put_line(
        'test failed: receptionist was allowed to call.'
    );

exception
    when others then
        dbms_output.put_line('access restriction working.');
        dbms_output.put_line('error: ' || sqlerrm);
end;
/
delete from queue_history
where queue_id = 7;
select
    history_id,
    queue_id,
    action_type,
    staff_id,
    action_time
from queue_history
where queue_id = 7
order by action_time;
update queue_tickets
set queue_status = 'waiting'
where queue_id = 6;

select
    q.queue_id,
    q.queue_number,
    q.queue_status,
    a.appointment_id,
    p.first_name || ' ' || p.last_name as patient_name
from queue_tickets q
join appointments a
    on q.appointment_id = a.appointment_id
join patients p
    on a.patient_id = p.patient_id
where q.queue_id in (4, 5, 6, 7)
order by q.queue_id;

