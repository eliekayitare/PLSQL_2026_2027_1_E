
CREATE OR REPLACE PACKAGE constants_pkg AS

    -- Account statuses
    c_account_active CONSTANT VARCHAR2(20) := 'Active';
    c_account_disabled CONSTANT VARCHAR2(20) := 'Disabled';

    -- Employment statuses
    c_staff_active CONSTANT VARCHAR2(20) := 'Active';
    c_staff_inactive CONSTANT VARCHAR2(20) := 'Inactive';

    -- Department statuses
    c_department_active CONSTANT VARCHAR2(20) := 'Active';
    c_department_inactive CONSTANT VARCHAR2(20) := 'Inactive';

    -- Appointment statuses
    c_appointment_scheduled CONSTANT VARCHAR2(20) := 'Scheduled';
    c_appointment_confirmed CONSTANT VARCHAR2(20) := 'Confirmed';
    c_appointment_cancelled CONSTANT VARCHAR2(20) := 'Cancelled';
    c_appointment_completed CONSTANT VARCHAR2(20) := 'Completed';
    c_appointment_no_show CONSTANT VARCHAR2(20) := 'No-Show';

    -- Queue statuses
    c_queue_waiting CONSTANT VARCHAR2(20) := 'Waiting';
    c_queue_called CONSTANT VARCHAR2(20) := 'Called';
    c_queue_in_service CONSTANT VARCHAR2(20) := 'In Service';
    c_queue_completed CONSTANT VARCHAR2(20) := 'Completed';
    c_queue_skipped CONSTANT VARCHAR2(20) := 'Skipped';

    -- Queue history actions
    c_action_checked_in CONSTANT VARCHAR2(30) := 'CHECKED_IN';
    c_action_called CONSTANT VARCHAR2(30) := 'CALLED';
    c_action_service_started CONSTANT VARCHAR2(30) := 'SERVICE_STARTED';
    c_action_service_completed CONSTANT VARCHAR2(30) := 'SERVICE_COMPLETED';
    c_action_skipped CONSTANT VARCHAR2(30) := 'SKIPPED';

    -- General system values
    c_default_queue_size CONSTANT PLS_INTEGER := 20;
    c_minutes_per_hour CONSTANT PLS_INTEGER := 60;
    c_minutes_per_day CONSTANT PLS_INTEGER := 1440;

END constants_pkg;
/

----Testing 
--SET SERVEROUTPUT ON;
--
--BEGIN
--    DBMS_OUTPUT.PUT_LINE('Appointment status: ' ||
--        constants_pkg.c_appointment_confirmed);
--
--    DBMS_OUTPUT.PUT_LINE('Queue status: ' ||
--        constants_pkg.c_queue_waiting);
--
--    DBMS_OUTPUT.PUT_LINE('Queue action: ' ||
--        constants_pkg.c_action_checked_in);
--
--    DBMS_OUTPUT.PUT_LINE('Default queue size: ' ||
--        constants_pkg.c_default_queue_size);
--
--    DBMS_OUTPUT.PUT_LINE('Minutes per day: ' ||
--        constants_pkg.c_minutes_per_day);
--END;
--/
