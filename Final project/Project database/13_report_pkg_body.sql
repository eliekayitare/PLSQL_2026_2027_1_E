
create or replace package body report_pkg as

    ------------------------------------------------------------------
    -- 1. daily queue summary
    ------------------------------------------------------------------
    procedure display_daily_summary (
        p_queue_date in date
    ) is
        v_total       number := 0;
        v_waiting     number := 0;
        v_called      number := 0;
        v_in_service  number := 0;
        v_completed   number := 0;
        v_skipped     number := 0;
    begin
        select
            count(*),
            nvl(sum(case when queue_status = 'waiting'
                         then 1 else 0 end), 0),
            nvl(sum(case when queue_status = 'called'
                         then 1 else 0 end), 0),
            nvl(sum(case when queue_status = 'in service'
                         then 1 else 0 end), 0),
            nvl(sum(case when queue_status = 'completed'
                         then 1 else 0 end), 0),
            nvl(sum(case when queue_status = 'skipped'
                         then 1 else 0 end), 0)
        into
            v_total,
            v_waiting,
            v_called,
            v_in_service,
            v_completed,
            v_skipped
        from queue_tickets
        where queue_date = trunc(p_queue_date);

        dbms_output.put_line('========== daily queue summary ==========');
        dbms_output.put_line('queue date: ' ||
                             to_char(p_queue_date, 'dd-mon-yyyy'));
        dbms_output.put_line('total tickets: ' || v_total);
        dbms_output.put_line('waiting: ' || v_waiting);
        dbms_output.put_line('called: ' || v_called);
        dbms_output.put_line('in service: ' || v_in_service);
        dbms_output.put_line('completed: ' || v_completed);
        dbms_output.put_line('skipped: ' || v_skipped);
        dbms_output.put_line('=========================================');
    end display_daily_summary;


    ------------------------------------------------------------------
    -- 2. department queue summary
    ------------------------------------------------------------------
    procedure display_department_summary (
        p_department_id in departments.department_id%type,
        p_queue_date    in date
    ) is
        v_department_name departments.department_name%type;
        v_total            number := 0;
        v_waiting          number := 0;
        v_called           number := 0;
        v_in_service       number := 0;
        v_completed        number := 0;
        v_skipped          number := 0;
    begin
        select department_name
        into v_department_name
        from departments
        where department_id = p_department_id;

        select
            count(*),
            nvl(sum(case when q.queue_status = 'waiting'
                         then 1 else 0 end), 0),
            nvl(sum(case when q.queue_status = 'called'
                         then 1 else 0 end), 0),
            nvl(sum(case when q.queue_status = 'in service'
                         then 1 else 0 end), 0),
            nvl(sum(case when q.queue_status = 'completed'
                         then 1 else 0 end), 0),
            nvl(sum(case when q.queue_status = 'skipped'
                         then 1 else 0 end), 0)
        into
            v_total,
            v_waiting,
            v_called,
            v_in_service,
            v_completed,
            v_skipped
        from queue_tickets q
        join appointments a
            on a.appointment_id = q.appointment_id
        where a.department_id = p_department_id
          and q.queue_date = trunc(p_queue_date);

        dbms_output.put_line('======= department queue summary =======');
        dbms_output.put_line('department: ' || v_department_name);
        dbms_output.put_line('queue date: ' ||
                             to_char(p_queue_date, 'dd-mon-yyyy'));
        dbms_output.put_line('total tickets: ' || v_total);
        dbms_output.put_line('waiting: ' || v_waiting);
        dbms_output.put_line('called: ' || v_called);
        dbms_output.put_line('in service: ' || v_in_service);
        dbms_output.put_line('completed: ' || v_completed);
        dbms_output.put_line('skipped: ' || v_skipped);
        dbms_output.put_line('========================================');
    end display_department_summary;


    ------------------------------------------------------------------
    -- 3. doctor performance report
    ------------------------------------------------------------------
    procedure display_doctor_performance (
        p_staff_id   in staff.staff_id%type,
        p_start_date in date,
        p_end_date   in date
    ) is
        v_doctor_name varchar2(100);
        v_total_completed number := 0;
        v_average_waiting number := 0;
        v_average_service number := 0;
    begin
        if p_start_date is null or p_end_date is null
           or trunc(p_start_date) > trunc(p_end_date) then
            raise_application_error(
                -20301,
                'invalid report date range.'
            );
        end if;

        select first_name || ' ' || last_name
        into v_doctor_name
        from staff
        where staff_id = p_staff_id
          and job_title = 'doctor';

        select
            count(distinct case
                when h.action_type = 'service_completed'
                then q.queue_id
            end),
            nvl(round(avg(
                case
                    when h.action_type = 'called'
                    then (
                        select
                            (cast(h.action_time as date) -
                             cast(ci.action_time as date)) * 1440
                        from queue_history ci
                        where ci.queue_id = q.queue_id
                          and ci.action_type = 'checked_in'
                          and ci.history_id = (
                              select min(ci2.history_id)
                              from queue_history ci2
                              where ci2.queue_id = q.queue_id
                                and ci2.action_type = 'checked_in'
                          )
                    )
                end
            ), 2), 0),
            nvl(round(avg(
                case
                    when h.action_type = 'service_completed'
                    then (
                        select
                            (cast(h.action_time as date) -
                             cast(ss.action_time as date)) * 1440
                        from queue_history ss
                        where ss.queue_id = q.queue_id
                          and ss.action_type = 'service_started'
                          and ss.history_id = (
                              select min(ss2.history_id)
                              from queue_history ss2
                              where ss2.queue_id = q.queue_id
                                and ss2.action_type = 'service_started'
                          )
                    )
                end
            ), 2), 0)
        into
            v_total_completed,
            v_average_waiting,
            v_average_service
        from queue_history h
        join queue_tickets q
            on q.queue_id = h.queue_id
        where h.staff_id = p_staff_id
          and h.action_type in ('called', 'service_completed')
          and h.action_time >= trunc(p_start_date)
          and h.action_time < trunc(p_end_date) + 1;

        dbms_output.put_line('========= doctor performance =========');
        dbms_output.put_line('doctor: ' || v_doctor_name);
        dbms_output.put_line('completed patients: ' || v_total_completed);
        dbms_output.put_line('average waiting time: ' ||
                             v_average_waiting || ' minutes');
        dbms_output.put_line('average service time: ' ||
                             v_average_service || ' minutes');
        dbms_output.put_line('======================================');
    end display_doctor_performance;



    ------------------------------------------------------------------
    -- 4. long waiting patients report
    ------------------------------------------------------------------
    procedure display_long_waiting_patients (
        p_queue_date        in date,
        p_threshold_minutes in number default 30
    ) is
        v_count number := 0;
    begin
        if p_threshold_minutes is null or p_threshold_minutes < 0 then
            raise_application_error(
                -20302,
                'waiting-time threshold must be zero or greater.'
            );
        end if;

        dbms_output.put_line('======= long waiting patients =======');
        dbms_output.put_line('queue date: ' ||
                             to_char(p_queue_date, 'dd-mon-yyyy'));
        dbms_output.put_line('threshold: ' ||
                             p_threshold_minutes || ' minutes');

        for rec in (
            select
                q.queue_number,
                p.patient_id,
                p.first_name || ' ' || p.last_name as patient_name,
                d.department_name,
                s.service_name,
                c.counter_name,
                round(
                    (cast(called_event.action_time as date) -
                     cast(checkin_event.action_time as date)) * 1440,
                    2
                ) as waiting_minutes
            from queue_tickets q
            join appointments a
                on a.appointment_id = q.appointment_id
            join patients p
                on p.patient_id = a.patient_id
            join departments d
                on d.department_id = a.department_id
            left join services s
                on s.service_id = q.service_id
            left join counters c
                on c.counter_id = q.counter_id
            join queue_history checkin_event
                on checkin_event.queue_id = q.queue_id
               and checkin_event.action_type = 'checked_in'
            join queue_history called_event
                on called_event.queue_id = q.queue_id
               and called_event.action_type = 'called'
            where q.queue_date = trunc(p_queue_date)
              and checkin_event.history_id = (
                  select min(h1.history_id)
                  from queue_history h1
                  where h1.queue_id = q.queue_id
                    and h1.action_type = 'checked_in'
              )
              and called_event.history_id = (
                  select min(h2.history_id)
                  from queue_history h2
                  where h2.queue_id = q.queue_id
                    and h2.action_type = 'called'
              )
              and (
                  (cast(called_event.action_time as date) -
                   cast(checkin_event.action_time as date)) * 1440
              ) > p_threshold_minutes
            order by waiting_minutes desc
        ) loop
            v_count := v_count + 1;

            dbms_output.put_line(
                'queue: ' || rec.queue_number ||
                ' | patient: ' || rec.patient_name ||
                ' | department: ' || rec.department_name ||
                ' | service: ' || nvl(rec.service_name, 'not assigned') ||
                ' | counter: ' || nvl(rec.counter_name, 'not assigned') ||
                ' | waiting: ' || rec.waiting_minutes || ' minutes'
            );
        end loop;

        if v_count = 0 then
            dbms_output.put_line(
                'no patients exceeded the waiting-time threshold.'
            );
        else
            dbms_output.put_line('patients found: ' || v_count);
        end if;

        dbms_output.put_line('====================================');
    end display_long_waiting_patients;


end report_pkg;
/

select column_name, data_type
from user_tab_columns
where table_name = 'staff'
order by column_id;

select object_name, object_type, status
from user_objects
where object_name = 'report_pkg'
order by object_type;
