
set serveroutput on;

declare
    v_start_date date;
    v_end_date   date;
begin
    -- find the earliest and latest queue dates.
    select min(queue_date), max(queue_date)
    into v_start_date, v_end_date
    from queue_tickets;

    if v_start_date is null then
        dbms_output.put_line('no queue records are available.');
    else

        ------------------------------------------------------------
        -- test 1: daily queue summary
        ------------------------------------------------------------
        dbms_output.put_line(chr(10));
        dbms_output.put_line('test 1: daily queue summary');

        report_pkg.display_daily_summary(v_end_date);


        ------------------------------------------------------------
        -- test 2: department queue summary
        -- department 1 = general medicine
        ------------------------------------------------------------
        dbms_output.put_line(chr(10));
        dbms_output.put_line('test 2: department queue summary');

        report_pkg.display_department_summary(
            p_department_id => 1,
            p_queue_date    => v_end_date
        );


        ------------------------------------------------------------
        -- test 3: doctor performance
        -- staff 101 = peter nkurunziza
        ------------------------------------------------------------
        dbms_output.put_line(chr(10));
        dbms_output.put_line('test 3: doctor performance');

        report_pkg.display_doctor_performance(
            p_staff_id   => 101,
            p_start_date => v_start_date,
            p_end_date   => v_end_date
        );


        ------------------------------------------------------------
        -- test 4: long waiting patients
        -- threshold = 0 minutes for testing
        ------------------------------------------------------------
        dbms_output.put_line(chr(10));
        dbms_output.put_line('test 4: long waiting patients');

        report_pkg.display_long_waiting_patients(
            p_queue_date        => v_end_date,
            p_threshold_minutes => 0
        );

    end if;
end;
/
