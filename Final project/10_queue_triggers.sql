
----------------------------------------------------------------
-- trigger 1: queue status rules
-- enforce valid queue ticket creation and status transitions.
----------------------------------------------------------------

create or replace trigger trg_queue_status_rules
before insert or update of queue_status
on queue_tickets
for each row
declare
    v_appointment_status appointments.appointment_status%type;
begin

    if inserting then

        -- a new queue ticket must belong to a confirmed appointment.
        select appointment_status
        into v_appointment_status
        from appointments
        where appointment_id = :new.appointment_id;

        if v_appointment_status <> constants_pkg.c_appointment_confirmed then
            raise_application_error(
                -20201,
                'queue tickets can only be created for confirmed appointments.'
            );
        end if;

        if :new.queue_status <> constants_pkg.c_queue_waiting then
            raise_application_error(
                -20202,
                'a new queue ticket must have waiting status.'
            );
        end if;

    elsif updating('queue_status') then

        -- allow an update that does not change the status.
        if :old.queue_status = :new.queue_status then
            return;
        end if;

        -- waiting -> called or skipped.
        if :old.queue_status = constants_pkg.c_queue_waiting then

            if :new.queue_status not in (
                constants_pkg.c_queue_called,
                constants_pkg.c_queue_skipped
            ) then
                raise_application_error(
                    -20203,
                    'waiting tickets can only become called or skipped.'
                );
            end if;

        -- called -> in service or skipped.
        elsif :old.queue_status = constants_pkg.c_queue_called then

            if :new.queue_status not in (
                constants_pkg.c_queue_in_service,
                constants_pkg.c_queue_skipped
            ) then
                raise_application_error(
                    -20204,
                    'called tickets can only become in service or skipped.'
                );
            end if;

        -- in service -> completed.
        elsif :old.queue_status = constants_pkg.c_queue_in_service then

            if :new.queue_status <> constants_pkg.c_queue_completed then
                raise_application_error(
                    -20205,
                    'in service tickets can only become completed.'
                );
            end if;

        -- completed and skipped are final states.
        else
            raise_application_error(
                -20206,
                'completed or skipped tickets cannot change status.'
            );
        end if;

    end if;

end;
/
show errors trigger trg_queue_status_rules;


----------------------------------------------------------------
-- trigger 2: queue history rules
-- ensure a history event matches the current ticket status.
----------------------------------------------------------------

create or replace trigger trg_queue_history_rules
before insert
on queue_history
for each row
declare
    v_queue_status queue_tickets.queue_status%type;
begin

    select queue_status
    into v_queue_status
    from queue_tickets
    where queue_id = :new.queue_id;

    -- checked_in must match waiting.
    if :new.action_type = constants_pkg.c_action_checked_in then

        if v_queue_status <> constants_pkg.c_queue_waiting then
            raise_application_error(
                -20210,
                'checked_in history requires waiting queue status.'
            );
        end if;

    -- called must match called.
    elsif :new.action_type = constants_pkg.c_action_called then

        if v_queue_status <> constants_pkg.c_queue_called then
            raise_application_error(
                -20211,
                'called history requires called queue status.'
            );
        end if;

    -- service_started must match in service.
    elsif :new.action_type = constants_pkg.c_action_service_started then

        if v_queue_status <> constants_pkg.c_queue_in_service then
            raise_application_error(
                -20212,
                'service_started history requires in service status.'
            );
        end if;

    -- service_completed must match completed.
    elsif :new.action_type = constants_pkg.c_action_service_completed then

        if v_queue_status <> constants_pkg.c_queue_completed then
            raise_application_error(
                -20213,
                'service_completed history requires completed status.'
            );
        end if;

    -- skipped must match skipped.
    elsif :new.action_type = constants_pkg.c_action_skipped then

        if v_queue_status <> constants_pkg.c_queue_skipped then
            raise_application_error(
                -20214,
                'skipped history requires skipped status.'
            );
        end if;

    else
        raise_application_error(
            -20215,
            'unsupported queue history action.'
        );
    end if;

end;
/
show errors trigger trg_queue_history_rules;


----------------------------------------------------------------
-- trigger 3: queue history protection
-- audit history cannot be updated or deleted.
----------------------------------------------------------------

create or replace trigger trg_queue_history_protect
before update or delete
on queue_history
for each row
begin

    raise_application_error(
        -20220,
        'queue history is protected and cannot be updated or deleted.'
    );

end;
/
show errors trigger trg_queue_history_protect;

select
    trigger_name,
    status,
    triggering_event
from user_triggers
where trigger_name in (
    'trg_queue_status_rules',
    'trg_queue_history_rules',
    'trg_queue_history_protect'
)
order by trigger_name;

select
    name,
    type,
    line,
    position,
    text
from user_errors
where name in (
    'trg_queue_status_rules',
    'trg_queue_history_rules',
    'trg_queue_history_protect'
)
order by name, sequence;

