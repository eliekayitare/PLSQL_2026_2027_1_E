
create or replace package queue_pkg as

    -- register a patient who arrives for a confirmed appointment.
    procedure check_in_patient (
        p_appointment_id in appointments.appointment_id%type,
        p_staff_id in staff.staff_id%type,
        p_queue_id out queue_tickets.queue_id%type,
        p_queue_number out queue_tickets.queue_number%type
    );

    -- select the next eligible patient for a doctor.
    procedure call_next_patient (
        p_doctor_id in staff.staff_id%type,
        p_queue_id  out queue_tickets.queue_id%type
    );

    -- record when a doctor starts serving a patient.
    procedure start_service (
        p_queue_id in queue_tickets.queue_id%type,
        p_staff_id in staff.staff_id%type
    );

    -- record when the doctor finishes serving a patient.
    procedure complete_service (
        p_queue_id in queue_tickets.queue_id%type,
        p_staff_id in staff.staff_id%type
    );

    -- skip a patient and record the reason.
    procedure skip_patient (
        p_queue_id in queue_tickets.queue_id%type,
        p_staff_id in staff.staff_id%type,
        p_remarks  in queue_history.remarks%type default null
    );

end queue_pkg;
/
