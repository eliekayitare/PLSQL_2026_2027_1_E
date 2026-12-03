
create or replace package audit_pkg as

    -- display the complete history of one queue ticket.
    procedure display_queue_history (
        p_queue_id in queue_tickets.queue_id%type
    );

    -- display queue activities performed by a staff member
    -- within a specified date range.
    procedure display_staff_activity (
        p_staff_id   in staff.staff_id%type,
        p_start_date in date,
        p_end_date   in date
    );

    -- display all queue activities for a particular date.
    procedure display_daily_audit (
        p_queue_date in date
    );

end audit_pkg;
/
select object_name, object_type, status
from user_objects
where object_name = 'audit_pkg';