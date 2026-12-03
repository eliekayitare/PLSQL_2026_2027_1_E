
set serveroutput on;

declare
    v_count number;
begin
    dbms_output.put_line('========================================');
    dbms_output.put_line('digital queue management system');
    dbms_output.put_line('final schema validation');
    dbms_output.put_line('========================================');

    ------------------------------------------------------------
    -- test 1: required tables
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_tables
    where table_name in (
        'patients',
        'departments',
        'staff',
        'appointments',
        'queue_tickets',
        'queue_history',
        'roles',
        'system_users',
        'services',
        'counters'
    );

    dbms_output.put_line(
        'required tables found: ' || v_count || ' / 10'
    );

    ------------------------------------------------------------
    -- test 2: required packages
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_objects
    where object_type = 'package'
      and status = 'valid'
      and object_name in (
          'constants_pkg',
          'queue_util_pkg',
          'queue_pkg',
          'audit_pkg',
          'report_pkg'
      );

    dbms_output.put_line(
        'valid package specifications: ' || v_count || ' / 5'
    );

    ------------------------------------------------------------
    -- test 3: package bodies
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_objects
    where object_type = 'package body'
      and status = 'valid'
      and object_name in (
          'queue_util_pkg',
          'queue_pkg',
          'audit_pkg',
          'report_pkg'
      );

    dbms_output.put_line(
        'valid package bodies: ' || v_count || ' / 4'
    );

    ------------------------------------------------------------
    -- test 4: required triggers
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_triggers
    where status = 'enabled'
      and trigger_name in (
          'trg_queue_status_rules',
          'trg_queue_history_rules',
          'trg_queue_history_protect'
      );

    dbms_output.put_line(
        'enabled triggers: ' || v_count || ' / 3'
    );

    ------------------------------------------------------------
    -- test 5: required sequences
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_sequences
    where sequence_name in (
        'queue_tickets_seq',
        'queue_history_seq'
    );

    dbms_output.put_line(
        'required sequences found: ' || v_count || ' / 2'
    );

        ------------------------------------------------------------
    -- test 6: required foreign key constraints
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_constraints
    where constraint_type = 'r'
      and status = 'enabled'
      and constraint_name in (
          'fk_appointment_service',
          'fk_ticket_service',
          'fk_ticket_counter'
      );

    dbms_output.put_line(
        'new foreign keys found: ' || v_count || ' / 3'
    );
    ------------------------------------------------------------
    -- test 7: required service and counter columns
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_tab_columns
    where
        (table_name = 'appointments'
         and column_name = 'service_id')
        or
        (table_name = 'queue_tickets'
         and column_name in ('service_id', 'counter_id'));

    dbms_output.put_line(
        'new service/counter columns found: ' || v_count || ' / 3'
    );

    ------------------------------------------------------------
    -- test 8: invalid database objects
    ------------------------------------------------------------
    select count(*)
    into v_count
    from user_errors
    where name in (
        'constants_pkg',
        'queue_util_pkg',
        'queue_pkg',
        'audit_pkg',
        'report_pkg',
        'trg_queue_status_rules',
        'trg_queue_history_rules',
        'trg_queue_history_protect'
    );

    dbms_output.put_line(
        'compilation errors found: ' || v_count
    );

    dbms_output.put_line('========================================');
    dbms_output.put_line('schema validation completed');
    dbms_output.put_line('========================================');

end;
/
