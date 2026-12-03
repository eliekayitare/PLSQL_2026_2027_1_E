
create or replace package body audit_pkg as

    ----------------------------------------------------------------
    -- 1. display queue history
    -- display every recorded event for one queue ticket.
    ----------------------------------------------------------------
    procedure display_queue_history (
        p_queue_id in queue_tickets.queue_id%type
    )
    is
        v_count number;
    begin
        select count(*)
        into v_count
        from queue_tickets
        where queue_id = p_queue_id;

        if v_count = 0 then
            raise_application_error(
                -20101,
                'queue ticket does not exist.'
            );
        end if;

        dbms_output.put_line('====================================');
        dbms_output.put_line('        queue history report        ');
        dbms_output.put_line('====================================');
        dbms_output.put_line('queue id: ' || p_queue_id);

        for rec in (
            select
                h.history_id,
                h.staff_id,
                s.first_name || ' ' || s.last_name as staff_name,
                h.action_type,
                h.action_time,
                h.remarks
            from queue_history h
            join staff s
                on h.staff_id = s.staff_id
            where h.queue_id = p_queue_id
            order by h.action_time, h.history_id
        )
        loop
            dbms_output.put_line('------------------------------------');
            dbms_output.put_line('history id: ' || rec.history_id);
            dbms_output.put_line('staff: ' || rec.staff_name);
            dbms_output.put_line('action: ' || rec.action_type);
            dbms_output.put_line(
                'time: ' ||
                to_char(rec.action_time, 'dd-mon-yyyy hh:mi:ss am')
            );
            dbms_output.put_line(
                'remarks: ' || nvl(rec.remarks, 'none')
            );
        end loop;

        dbms_output.put_line('====================================');

    end display_queue_history;


    ----------------------------------------------------------------
    -- 2. display staff activity
    -- display activities performed by one staff member.
    ----------------------------------------------------------------
    procedure display_staff_activity (
        p_staff_id   in staff.staff_id%type,
        p_start_date in date,
        p_end_date   in date
    )
    is
        v_count number;
    begin
        if p_start_date is null or p_end_date is null then
            raise_application_error(
                -20102,
                'start date and end date are required.'
            );
        end if;

        if p_start_date > p_end_date then
            raise_application_error(
                -20103,
                'start date cannot be after end date.'
            );
        end if;

        select count(*)
        into v_count
        from staff
        where staff_id = p_staff_id;

        if v_count = 0 then
            raise_application_error(
                -20104,
                'staff member does not exist.'
            );
        end if;

        dbms_output.put_line('====================================');
        dbms_output.put_line('        staff activity report       ');
        dbms_output.put_line('====================================');
        dbms_output.put_line('staff id: ' || p_staff_id);
        dbms_output.put_line(
            'period: ' ||
            to_char(p_start_date, 'dd-mon-yyyy') ||
            ' to ' ||
            to_char(p_end_date, 'dd-mon-yyyy')
        );

        v_count := 0;

        for rec in (
            select
                h.history_id,
                h.queue_id,
                q.queue_number,
                h.action_type,
                h.action_time,
                h.remarks
            from queue_history h
            join queue_tickets q
                on h.queue_id = q.queue_id
            where h.staff_id = p_staff_id
              and h.action_time >= cast(p_start_date as timestamp)
              and h.action_time < cast(p_end_date + 1 as timestamp)
            order by h.action_time, h.history_id
        )
        loop
            v_count := v_count + 1;

            dbms_output.put_line('------------------------------------');
            dbms_output.put_line('history id: ' || rec.history_id);
            dbms_output.put_line('queue id: ' || rec.queue_id);
            dbms_output.put_line('queue number: ' || rec.queue_number);
            dbms_output.put_line('action: ' || rec.action_type);
            dbms_output.put_line(
                'time: ' ||
                to_char(rec.action_time, 'dd-mon-yyyy hh:mi:ss am')
            );
            dbms_output.put_line(
                'remarks: ' || nvl(rec.remarks, 'none')
            );
        end loop;

        if v_count = 0 then
            dbms_output.put_line('no activities found for this period.');
        else
            dbms_output.put_line('total activities: ' || v_count);
        end if;

        dbms_output.put_line('====================================');

    end display_staff_activity;


    ----------------------------------------------------------------
    -- 3. display daily audit
    -- display all queue activities recorded on a given date.
    ----------------------------------------------------------------
    procedure display_daily_audit (
        p_queue_date in date
    )
    is
        v_count number := 0;
    begin
        if p_queue_date is null then
            raise_application_error(
                -20105,
                'queue date is required.'
            );
        end if;

        dbms_output.put_line('====================================');
        dbms_output.put_line('          daily queue audit         ');
        dbms_output.put_line('====================================');
        dbms_output.put_line(
            'date: ' || to_char(p_queue_date, 'dd-mon-yyyy')
        );

        for rec in (
            select
                h.history_id,
                h.queue_id,
                q.queue_number,
                h.staff_id,
                s.first_name || ' ' || s.last_name as staff_name,
                h.action_type,
                h.action_time,
                h.remarks
            from queue_history h
            join queue_tickets q
                on h.queue_id = q.queue_id
            join staff s
                on h.staff_id = s.staff_id
            where h.action_time >= cast(trunc(p_queue_date) as timestamp)
              and h.action_time < cast(trunc(p_queue_date) + 1 as timestamp)
            order by h.action_time, h.history_id
        )
        loop
            v_count := v_count + 1;

            dbms_output.put_line('------------------------------------');
            dbms_output.put_line('history id: ' || rec.history_id);
            dbms_output.put_line('queue id: ' || rec.queue_id);
            dbms_output.put_line('queue number: ' || rec.queue_number);
            dbms_output.put_line('staff: ' || rec.staff_name);
            dbms_output.put_line('action: ' || rec.action_type);
            dbms_output.put_line(
                'time: ' ||
                to_char(rec.action_time, 'dd-mon-yyyy hh:mi:ss am')
            );
            dbms_output.put_line(
                'remarks: ' || nvl(rec.remarks, 'none')
            );
        end loop;

        dbms_output.put_line('------------------------------------');
        dbms_output.put_line('total activities: ' || v_count);
        dbms_output.put_line('====================================');

    end display_daily_audit;

end audit_pkg;
/
--Testing
set serveroutput on;
begin
    audit_pkg.display_queue_history(4);
end;
/
begin
    audit_pkg.display_staff_activity(
        p_staff_id   => 106,
        p_start_date => date '2026-11-30',
        p_end_date   => date '2026-11-30'
    );
end;
/
begin
    audit_pkg.display_daily_audit(
        date '2026-11-30'
    );
end;
/
