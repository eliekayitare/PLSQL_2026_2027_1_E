
create or replace package body queue_pkg as

    ----------------------------------------------------------------
    -- 1. check in patient
    -- receptionist registers a patient with a confirmed appointment.
    ----------------------------------------------------------------
    
-- 1. check in patient
-- receptionist registers a patient with a confirmed appointment.

procedure check_in_patient (
    p_appointment_id in appointments.appointment_id%type,
    p_staff_id       in staff.staff_id%type,
    p_queue_id       out queue_tickets.queue_id%type,
    p_queue_number   out queue_tickets.queue_number%type
)
is
    v_department_id    appointments.department_id%type;
    v_appointment_date appointments.appointment_date%type;
    v_doctor_id        appointments.staff_id%type;
    v_service_id       appointments.service_id%type;
    v_counter_id       counters.counter_id%type;
    v_staff_count      number;
    v_service_count    number;
begin
    -- verify that the logged-in user is an active receptionist.
    dqms_auth_pkg.assert_role(
        p_staff_id => p_staff_id,
        p_role_id  => 2
    );
    
    -- check that the receptionist is active.
    select count(*)
    into v_staff_count
    from staff
    where staff_id = p_staff_id
      and job_title = 'receptionist'
      and employment_status = constants_pkg.c_staff_active;

    if v_staff_count = 0 then
        raise_application_error(
            -20010,
            'only active receptionists can check in patients.'
        );
    end if;

    -- lock appointment and retrieve its details.
    select department_id,
           appointment_date,
           staff_id,
           service_id
    into v_department_id,
         v_appointment_date,
         v_doctor_id,
         v_service_id
    from appointments
    where appointment_id = p_appointment_id
    for update;

    -- confirm that the assigned doctor is active.
    select count(*)
    into v_staff_count
    from staff
    where staff_id = v_doctor_id
      and job_title = 'doctor'
      and employment_status = constants_pkg.c_staff_active;

    if v_staff_count = 0 then
        raise_application_error(
            -20011,
            'the assigned doctor is not active.'
        );
    end if;

    -- validate appointment status and duplicate tickets.
    queue_util_pkg.validate_appointment(p_appointment_id);

    -- ensure that an appointment has a selected service.
    if v_service_id is null then
        raise_application_error(
            -20022,
            'the appointment has no assigned service.'
        );
    end if;

    -- verify that the service is active and belongs
    -- to the appointment department.
    select count(*)
    into v_service_count
    from services
    where service_id = v_service_id
      and department_id = v_department_id
      and service_status = 'active';

    if v_service_count = 0 then
        raise_application_error(
            -20023,
            'the selected service is inactive or belongs to another department.'
        );
    end if;

    -- find an active counter in the same department.
    select min(counter_id)
    into v_counter_id
    from counters
    where department_id = v_department_id
      and counter_status = 'active';

    if v_counter_id is null then
        raise_application_error(
            -20024,
            'no active counter is available in this department.'
        );
    end if;

    -- generate a new queue ticket id.
    p_queue_id := queue_tickets_seq.nextval;

    -- generate a department-based queue number.
    p_queue_number :=
        chr(64 + v_department_id) ||
        lpad(to_char(p_queue_id), 3, '0');

    -- create the queue ticket with service and counter.
    insert into queue_tickets (
        queue_id,
        appointment_id,
        queue_number,
        queue_date,
        check_in_time,
        called_time,
        queue_status,
        service_id,
        counter_id
    )
    values (
        p_queue_id,
        p_appointment_id,
        p_queue_number,
        trunc(sysdate),
        systimestamp,
        null,
        constants_pkg.c_queue_waiting,
        v_service_id,
        v_counter_id
    );

    -- record the check-in event.
    insert into queue_history (
        history_id,
        queue_id,
        staff_id,
        action_type,
        action_time,
        remarks
    )
    values (
        queue_history_seq.nextval,
        p_queue_id,
        p_staff_id,
        constants_pkg.c_action_checked_in,
        systimestamp,
        'patient checked in by receptionist.'
    );

    dbms_output.put_line('patient checked in successfully.');
    dbms_output.put_line('queue id: ' || p_queue_id);
    dbms_output.put_line('queue number: ' || p_queue_number);
    dbms_output.put_line('service id: ' || v_service_id);
    dbms_output.put_line('counter id: ' || v_counter_id);

end check_in_patient;


    ----------------------------------------------------------------
    -- 2. call next patient
    -- doctor calls the next waiting patient assigned to them.
    ----------------------------------------------------------------
    procedure call_next_patient (
        p_doctor_id in staff.staff_id%type,
        p_queue_id  out queue_tickets.queue_id%type
    )
    is
        v_staff_count number;

        cursor c_next_queue is
            select q.queue_id
            from queue_tickets q
            join appointments a
                on q.appointment_id = a.appointment_id
            where q.queue_date = trunc(sysdate)
              and q.queue_status = constants_pkg.c_queue_waiting
              and a.staff_id = p_doctor_id
              and a.appointment_date <= systimestamp
            order by a.appointment_date, q.check_in_time
            for update of q.queue_status skip locked;

        v_found boolean := false;

    begin
        
        -- verify that the logged-in user is an active doctor.
        dqms_auth_pkg.assert_role(
            p_staff_id => p_doctor_id,
            p_role_id  => 3
        );
        
        -- verify that the doctor is active.
        select count(*)
        into v_staff_count
        from staff
        where staff_id = p_doctor_id
          and job_title = 'doctor'
          and employment_status = constants_pkg.c_staff_active;

        if v_staff_count = 0 then
            raise_application_error(
                -20012,
                'doctor does not exist or is not active.'
            );
        end if;

        -- a doctor must finish or skip the current patient first.
        select count(*)
        into v_staff_count
        from queue_tickets q
        join appointments a
            on q.appointment_id = a.appointment_id
        where a.staff_id = p_doctor_id
          and q.queue_date = trunc(sysdate)
          and q.queue_status in (
              constants_pkg.c_queue_called,
              constants_pkg.c_queue_in_service
          );

        if v_staff_count > 0 then
            raise_application_error(
                -20013,
                'doctor already has a patient being processed.'
            );
        end if;

        -- find and lock the next eligible patient.
        for v_queue in c_next_queue loop

            update queue_tickets
            set queue_status = constants_pkg.c_queue_called,
                called_time = systimestamp
            where queue_id = v_queue.queue_id;

            insert into queue_history (
                history_id,
                queue_id,
                staff_id,
                action_type,
                action_time,
                remarks
            )
            values (
                queue_history_seq.nextval,
                v_queue.queue_id,
                p_doctor_id,
                constants_pkg.c_action_called,
                systimestamp,
                'patient called by doctor.'
            );

            p_queue_id := v_queue.queue_id;
            v_found := true;

            dbms_output.put_line(
                'patient called. queue id: ' || p_queue_id
            );

            exit;
        end loop;

        if not v_found then
            raise_application_error(
                -20014,
                'no waiting patients are available for this doctor today.'
            );
        end if;

    end call_next_patient;


    ----------------------------------------------------------------
    -- 3. start service
    -- doctor starts serving a patient who has been called.
    ----------------------------------------------------------------
    procedure start_service (
        p_queue_id in queue_tickets.queue_id%type,
        p_staff_id in staff.staff_id%type
    )
    is
        v_status queue_tickets.queue_status%type;
        v_doctor_id appointments.staff_id%type;
        v_count number;
    begin
        
        -- verify doctor identity and permissions.
        dqms_auth_pkg.assert_role(
            p_staff_id => p_staff_id,
            p_role_id  => 3
        );
        
        select q.queue_status, a.staff_id
        into v_status, v_doctor_id
        from queue_tickets q
        join appointments a
            on q.appointment_id = a.appointment_id
        where q.queue_id = p_queue_id
        for update of q.queue_status;

        if v_doctor_id <> p_staff_id then
            raise_application_error(
                -20015,
                'this patient is assigned to another doctor.'
            );
        end if;

        select count(*)
        into v_count
        from staff
        where staff_id = p_staff_id
          and job_title = 'doctor'
          and employment_status = constants_pkg.c_staff_active;

        if v_count = 0 then
            raise_application_error(
                -20016,
                'only an active doctor can start the service.'
            );
        end if;

        if v_status <> constants_pkg.c_queue_called then
            raise_application_error(
                -20017,
                'only a called patient can start service.'
            );
        end if;

        update queue_tickets
        set queue_status = constants_pkg.c_queue_in_service
        where queue_id = p_queue_id;

        insert into queue_history (
            history_id,
            queue_id,
            staff_id,
            action_type,
            action_time,
            remarks
        )
        values (
            queue_history_seq.nextval,
            p_queue_id,
            p_staff_id,
            constants_pkg.c_action_service_started,
            systimestamp,
            'doctor started serving the patient.'
        );

        dbms_output.put_line('service started successfully.');

    end start_service;


    ----------------------------------------------------------------
    -- 4. complete service
    -- doctor completes the patient's service.
    ----------------------------------------------------------------
    procedure complete_service (
        p_queue_id in queue_tickets.queue_id%type,
        p_staff_id in staff.staff_id%type
    )
    is
        v_status queue_tickets.queue_status%type;
        v_doctor_id appointments.staff_id%type;
    begin
        
        -- verify doctor identity and permissions.
        dqms_auth_pkg.assert_role(
            p_staff_id => p_staff_id,
            p_role_id  => 3
        );
        
        select q.queue_status, a.staff_id
        into v_status, v_doctor_id
        from queue_tickets q
        join appointments a
            on q.appointment_id = a.appointment_id
        where q.queue_id = p_queue_id
        for update of q.queue_status;

        if v_doctor_id <> p_staff_id then
            raise_application_error(
                -20018,
                'this patient is assigned to another doctor.'
            );
        end if;

        if v_status <> constants_pkg.c_queue_in_service then
            raise_application_error(
                -20019,
                'only a patient currently in service can be completed.'
            );
        end if;

        update queue_tickets
        set queue_status = constants_pkg.c_queue_completed
        where queue_id = p_queue_id;

        insert into queue_history (
            history_id,
            queue_id,
            staff_id,
            action_type,
            action_time,
            remarks
        )
        values (
            queue_history_seq.nextval,
            p_queue_id,
            p_staff_id,
            constants_pkg.c_action_service_completed,
            systimestamp,
            'doctor completed the service.'
        );

        dbms_output.put_line('service completed successfully.');

    end complete_service;


    ----------------------------------------------------------------
    -- 5. skip patient
    -- a waiting or called patient can be skipped.
    ----------------------------------------------------------------
    procedure skip_patient (
        p_queue_id in queue_tickets.queue_id%type,
        p_staff_id in staff.staff_id%type,
        p_remarks  in queue_history.remarks%type default null
    )
    is
        v_status queue_tickets.queue_status%type;
        v_doctor_id appointments.staff_id%type;
        v_count number;
    begin
    
        -- allow only authorized roles.
        dqms_auth_pkg.assert_any_role(
            p_staff_id => p_staff_id,
            p_role_1   => 3,
            p_role_2   => 2,
            p_role_3   => 4
        );
    
        select q.queue_status, a.staff_id
        into v_status, v_doctor_id
        from queue_tickets q
        join appointments a
            on q.appointment_id = a.appointment_id
        where q.queue_id = p_queue_id
        for update of q.queue_status;

        if v_status not in (
            constants_pkg.c_queue_waiting,
            constants_pkg.c_queue_called
        ) then
            raise_application_error(
                -20020,
                'only waiting or called patients can be skipped.'
            );
        end if;

        select count(*)
        into v_count
        from staff
        where staff_id = p_staff_id
          and employment_status = constants_pkg.c_staff_active
          and (
              (job_title = 'doctor' and staff_id = v_doctor_id)
              or job_title in ('receptionist', 'department manager')
          );

        if v_count = 0 then
            raise_application_error(
                -20021,
                'you are not authorized to skip this patient.'
            );
        end if;

        update queue_tickets
        set queue_status = constants_pkg.c_queue_skipped
        where queue_id = p_queue_id;

        insert into queue_history (
            history_id,
            queue_id,
            staff_id,
            action_type,
            action_time,
            remarks
        )
        values (
            queue_history_seq.nextval,
            p_queue_id,
            p_staff_id,
            constants_pkg.c_action_skipped,
            systimestamp,
            nvl(p_remarks, 'patient skipped.')
        );

        dbms_output.put_line('patient skipped successfully.');

    end skip_patient;

end queue_pkg;
/
