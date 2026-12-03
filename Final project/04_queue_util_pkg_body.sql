
create or replace package body queue_util_pkg as

    --------------------------------------------------
    -- function 1: calculate patient waiting time
    --------------------------------------------------
    function calculate_waiting_time (
        p_queue_id in queue_tickets.queue_id%type
    ) return number
    is
        v_waiting_time number;
    begin
        select round(
            (cast(c.called_time as date) -
             cast(ci.checkin_time as date)) * 1440,
            2
        )
        into v_waiting_time
        from (
            select min(action_time) as checkin_time
            from queue_history
            where queue_id = p_queue_id
              and action_type = constants_pkg.c_action_checked_in
        ) ci,
        (
            select min(action_time) as called_time
            from queue_history
            where queue_id = p_queue_id
              and action_type = constants_pkg.c_action_called
        ) c;

        return v_waiting_time;

    end calculate_waiting_time;


    --------------------------------------------------
    -- function 2: calculate service duration
    --------------------------------------------------
    function calculate_service_duration (
        p_queue_id in queue_tickets.queue_id%type
    ) return number
    is
        v_service_duration number;
    begin
        select round(
            (cast(sc.completed_time as date) -
             cast(ss.started_time as date)) * 1440,
            2
        )
        into v_service_duration
        from (
            select min(action_time) as started_time
            from queue_history
            where queue_id = p_queue_id
              and action_type =
                  constants_pkg.c_action_service_started
        ) ss,
        (
            select min(action_time) as completed_time
            from queue_history
            where queue_id = p_queue_id
              and action_type =
                  constants_pkg.c_action_service_completed
        ) sc;

        return v_service_duration;

    end calculate_service_duration;


    --------------------------------------------------
    -- function 3: check active queue membership
    --------------------------------------------------
    function has_active_queue (
        p_patient_id in patients.patient_id%type
    ) return boolean
    is
        v_count number;
    begin
        select count(*)
        into v_count
        from queue_tickets q
        join appointments a
            on q.appointment_id = a.appointment_id
        where a.patient_id = p_patient_id
          and q.queue_status in (
              constants_pkg.c_queue_waiting,
              constants_pkg.c_queue_called,
              constants_pkg.c_queue_in_service
          );

        return v_count > 0;

    end has_active_queue;


    --------------------------------------------------
    -- procedure 1: validate an appointment
    --------------------------------------------------
    procedure validate_appointment (
        p_appointment_id in appointments.appointment_id%type
    )
    is
        v_status appointments.appointment_status%type;
        v_count number;
    begin
        select appointment_status
        into v_status
        from appointments
        where appointment_id = p_appointment_id;

        if v_status <> constants_pkg.c_appointment_confirmed then
            raise_application_error(
                -20001,
                'appointment must be confirmed before check-in.'
            );
        end if;

        select count(*)
        into v_count
        from queue_tickets
        where appointment_id = p_appointment_id;

        if v_count > 0 then
            raise_application_error(
                -20002,
                'this appointment already has a queue ticket.'
            );
        end if;

        dbms_output.put_line(
            'appointment ' || p_appointment_id ||
            ' is valid for queue registration.'
        );

    exception
        when no_data_found then
            raise_application_error(
                -20003,
                'appointment does not exist.'
            );

    end validate_appointment;


    --------------------------------------------------
    -- procedure 2: display queue ticket information
    --------------------------------------------------
    procedure display_queue_ticket (
        p_queue_id in queue_tickets.queue_id%type
    )
    is
        v_queue_number queue_tickets.queue_number%type;
        v_patient_name varchar2(120);
        v_department_name departments.department_name%type;
        v_status queue_tickets.queue_status%type;
        v_checkin_time queue_tickets.check_in_time%type;
    begin
        select
            q.queue_number,
            p.first_name || ' ' || p.last_name,
            d.department_name,
            q.queue_status,
            q.check_in_time
        into
            v_queue_number,
            v_patient_name,
            v_department_name,
            v_status,
            v_checkin_time
        from queue_tickets q
        join appointments a
            on q.appointment_id = a.appointment_id
        join patients p
            on a.patient_id = p.patient_id
        join departments d
            on a.department_id = d.department_id
        where q.queue_id = p_queue_id;

        dbms_output.put_line('--- queue ticket ---');
        dbms_output.put_line('queue id: ' || p_queue_id);
        dbms_output.put_line('queue number: ' || v_queue_number);
        dbms_output.put_line('patient: ' || v_patient_name);
        dbms_output.put_line('department: ' || v_department_name);
        dbms_output.put_line('status: ' || v_status);
        dbms_output.put_line(
            'check-in time: ' ||
            to_char(v_checkin_time, 'dd-mon-yyyy hh:mi am')
        );

    exception
        when no_data_found then
            dbms_output.put_line(
                'no queue ticket found with id ' || p_queue_id
            );

    end display_queue_ticket;

end queue_util_pkg;
/


set serveroutput on;
--Testing
begin
   dbms_output.put_line(
       'waiting time: ' ||
       queue_util_pkg.calculate_waiting_time(1) ||
       ' minutes'
   );
end;
/

begin
   dbms_output.put_line(
       'service duration: ' ||
       queue_util_pkg.calculate_service_duration(1) ||
       ' minutes'
   );
end;
/


declare
   v_result boolean;
begin
   v_result := queue_util_pkg.has_active_queue(1);

   if v_result then
       dbms_output.put_line(
           'patient has an active queue ticket.'
       );
   else
       dbms_output.put_line(
           'patient has no active queue ticket.'
       );
   end if;
end;
/

update queue_tickets
set queue_status = 'completed'
where queue_id in (1, 2);

commit;

begin
   queue_util_pkg.validate_appointment(1003);
end;
/

begin
   queue_util_pkg.display_queue_ticket(1);
end;
/









