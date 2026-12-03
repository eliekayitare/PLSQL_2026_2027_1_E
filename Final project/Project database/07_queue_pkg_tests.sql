set serveroutput on;

declare
    v_queue_id number;
    v_queue_number varchar2(20);
begin
    queue_pkg.check_in_patient(
        p_appointment_id => 1008,
        p_staff_id       => 106,
        p_queue_id       => v_queue_id,
        p_queue_number   => v_queue_number
    );

    dbms_output.put_line('returned queue id: ' || v_queue_id);
    dbms_output.put_line('returned queue number: ' || v_queue_number);
end;
/

select
    q.queue_id,
    q.appointment_id,
    q.queue_number,
    q.queue_date,
    q.check_in_time,
    q.queue_status,
    p.first_name || ' ' || p.last_name as patient_name
from queue_tickets q
join appointments a
    on q.appointment_id = a.appointment_id
join patients p
    on a.patient_id = p.patient_id
where q.appointment_id = 1008;

select
    history_id,
    queue_id,
    staff_id,
    action_type,
    action_time,
    remarks
from queue_history
where queue_id = (
    select queue_id
    from queue_tickets
    where appointment_id = 1008
)
order by action_time;


set serveroutput on;

declare
    v_queue_id number;
begin
    queue_pkg.call_next_patient(
        p_doctor_id => 101,
        p_queue_id  => v_queue_id
    );

    dbms_output.put_line(
        'called queue id: ' || v_queue_id
    );
end;
/
select
    queue_id,
    queue_number,
    queue_status,
    called_time
from queue_tickets
where queue_id = 4;

select
    history_id,
    queue_id,
    staff_id,
    action_type,
    action_time,
    remarks
from queue_history
where queue_id = 4
order by action_time;

set serveroutput on;

begin
    queue_pkg.start_service(
        p_queue_id => 4,
        p_staff_id => 101
    );
end;
/
select
    queue_id,
    queue_number,
    queue_status
from queue_tickets
where queue_id = 4;

select
    history_id,
    queue_id,
    staff_id,
    action_type,
    action_time,
    remarks
from queue_history
where queue_id = 4
order by action_time;

set serveroutput on;

begin
    queue_pkg.complete_service(
        p_queue_id => 4,
        p_staff_id => 101
    );
end;
/
select
    queue_id,
    queue_number,
    queue_status
from queue_tickets
where queue_id = 4;

select
    history_id,
    queue_id,
    staff_id,
    action_type,
    action_time,
    remarks
from queue_history
where queue_id = 4
order by action_time;

insert into appointments (
    appointment_id,
    patient_id,
    staff_id,
    department_id,
    appointment_date,
    appointment_status
)
values (
    1009,
    2,
    101,
    1,
    cast(systimestamp + interval '10' minute as timestamp),
    'confirmed'
);

commit;

select appointment_id, appointment_status
from appointments
where appointment_id = 1009;

set serveroutput on;

declare
    v_queue_id number;
    v_queue_number varchar2(20);
begin
    queue_pkg.check_in_patient(
        p_appointment_id => 1009,
        p_staff_id       => 106,
        p_queue_id       => v_queue_id,
        p_queue_number   => v_queue_number
    );

    dbms_output.put_line('queue id: ' || v_queue_id);
    dbms_output.put_line('queue number: ' || v_queue_number);
end;
/

begin
    queue_pkg.skip_patient(
        p_queue_id => 5,
        p_staff_id => 101,
        p_remarks  => 'patient did not respond when called.'
    );
end;
/

select
    queue_id,
    queue_number,
    queue_status
from queue_tickets
where queue_id = 5;

select
    history_id,
    queue_id,
    staff_id,
    action_type,
    action_time,
    remarks
from queue_history
where queue_id = 5
order by action_time;
commit;