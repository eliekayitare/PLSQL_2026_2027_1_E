
create or replace package queue_util_pkg as

    -- function 1: calculate patient waiting time in minutes
    function calculate_waiting_time (
        p_queue_id in queue_tickets.queue_id%type
    ) return number;

    -- function 2: calculate patient service duration in minutes
    function calculate_service_duration (
        p_queue_id in queue_tickets.queue_id%type
    ) return number;

    -- function 3: check whether a patient has an active queue ticket
    function has_active_queue (
        p_patient_id in patients.patient_id%type
    ) return boolean;

    -- procedure 1: validate an appointment before queue creation
    procedure validate_appointment (
        p_appointment_id in appointments.appointment_id%type
    );

    -- procedure 2: display queue ticket information
    procedure display_queue_ticket (
        p_queue_id in queue_tickets.queue_id%type
    );

end queue_util_pkg;
/
