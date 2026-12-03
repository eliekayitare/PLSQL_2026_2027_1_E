
set serveroutput on;

declare
    ----------------------------------------------------------------
    -- example 1: parameterized explicit cursor
    -- display queue tickets for the most recent queue date.
    ----------------------------------------------------------------

    v_queue_date date;

    cursor c_queue (p_date date) is
        select
            q.queue_id,
            q.queue_number,
            p.first_name || ' ' || p.last_name as patient_name,
            d.department_name,
            a.appointment_date,
            q.queue_status
        from queue_tickets q
        join appointments a
            on a.appointment_id = q.appointment_id
        join patients p
            on p.patient_id = a.patient_id
        join departments d
            on d.department_id = a.department_id
        where q.queue_date = trunc(p_date)
        order by a.appointment_date, q.check_in_time;

    ----------------------------------------------------------------
    -- example 2: explicit cursor with open, fetch and close
    -- display the history of the most recent queue ticket.
    ----------------------------------------------------------------

    v_queue_id       queue_tickets.queue_id%type;
    v_history_id     queue_history.history_id%type;
    v_action_type    queue_history.action_type%type;
    v_action_time    queue_history.action_time%type;
    v_staff_name     varchar2(100);
    v_remarks        queue_history.remarks%type;

    cursor c_history (p_id number) is
        select
            h.history_id,
            h.action_type,
            h.action_time,
            s.first_name || ' ' || s.last_name as staff_name,
            h.remarks
        from queue_history h
        join staff s
            on s.staff_id = h.staff_id
        where h.queue_id = p_id
        order by h.action_time, h.history_id;

begin
    ----------------------------------------------------------------
    -- run example 1
    ----------------------------------------------------------------

    select max(queue_date)
    into v_queue_date
    from queue_tickets;

    dbms_output.put_line('======================================');
    dbms_output.put_line('example 1: queue ticket cursor');
    dbms_output.put_line('======================================');

    if v_queue_date is null then
        dbms_output.put_line('no queue tickets are available.');
    else
        dbms_output.put_line(
            'queue date: ' || to_char(v_queue_date, 'dd-mon-yyyy')
        );

        for rec in c_queue(v_queue_date) loop
            dbms_output.put_line(
                'queue id: ' || rec.queue_id ||
                ' | number: ' || rec.queue_number ||
                ' | patient: ' || rec.patient_name ||
                ' | department: ' || rec.department_name ||
                ' | status: ' || rec.queue_status
            );
        end loop;
    end if;

    ----------------------------------------------------------------
    -- run example 2
    ----------------------------------------------------------------

    select max(queue_id)
    into v_queue_id
    from queue_tickets;

    dbms_output.put_line(chr(10));
    dbms_output.put_line('======================================');
    dbms_output.put_line('example 2: queue history cursor');
    dbms_output.put_line('======================================');

    if v_queue_id is null then
        dbms_output.put_line('no queue ticket exists.');
    else
        dbms_output.put_line('queue id: ' || v_queue_id);

        open c_history(v_queue_id);

        loop
            fetch c_history
            into
                v_history_id,
                v_action_type,
                v_action_time,
                v_staff_name,
                v_remarks;

            exit when c_history%notfound;

            dbms_output.put_line(
                'history id: ' || v_history_id ||
                ' | action: ' || v_action_type ||
                ' | time: ' ||
                to_char(v_action_time, 'dd-mon-yyyy hh24:mi:ss') ||
                ' | staff: ' || v_staff_name
            );

            if v_remarks is not null then
                dbms_output.put_line('remarks: ' || v_remarks);
            end if;
        end loop;

        close c_history;
    end if;

    dbms_output.put_line('======================================');

end;
/
