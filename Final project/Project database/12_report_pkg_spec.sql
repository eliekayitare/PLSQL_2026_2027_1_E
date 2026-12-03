
create or replace package report_pkg as

    -- 1. display a summary of all queues for a selected date
    procedure display_daily_summary (
        p_queue_date in date
    );

    -- 2. display queue information for one department
    procedure display_department_summary (
        p_department_id in departments.department_id%type,
        p_queue_date    in date
    );

    -- 3. display a doctor's queue performance over a date range
    procedure display_doctor_performance (
        p_staff_id   in staff.staff_id%type,
        p_start_date in date,
        p_end_date   in date
    );

    -- 4. display patients whose waiting time exceeds a threshold
    procedure display_long_waiting_patients (
        p_queue_date       in date,
        p_threshold_minutes in number default 30
    );

end report_pkg;
/

select object_name, status
from user_objects
where object_name = 'report_pkg'
  and object_type = 'package';
