CREATE OR REPLACE PACKAGE pkg_ui AS
    PROCEDURE show_menu;
    PROCEDURE register_entry (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                              p_constructor_id IN NUMBER, p_position_order IN NUMBER,
                              p_laps_completed IN NUMBER, p_status_id IN NUMBER);
    PROCEDURE log_pit_stop (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER, p_lap IN NUMBER);
    PROCEDURE inspect_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER,
                               p_severity IN VARCHAR2, p_description IN VARCHAR2);
    PROCEDURE flag_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER);
    PROCEDURE report_breakdown (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                                p_category IN VARCHAR2, p_severity IN VARCHAR2, p_description IN VARCHAR2);
    PROCEDURE approve_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER);
    PROCEDURE suspend_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER, p_reason IN VARCHAR2);
    PROCEDURE set_season_lock (p_username IN VARCHAR2, p_year IN NUMBER, p_lock IN VARCHAR2);
    PROCEDURE override_result (p_username IN VARCHAR2, p_result_id IN NUMBER,
                               p_status_id IN NUMBER, p_note IN VARCHAR2);
    PROCEDURE set_user_status (p_username IN VARCHAR2, p_target IN VARCHAR2, p_status IN VARCHAR2);
    PROCEDURE show_warnings (p_username IN VARCHAR2, p_year IN NUMBER DEFAULT 2023);
    PROCEDURE show_circuit_risk (p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
    PROCEDURE show_constructor_reliability (p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
    PROCEDURE show_history (p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
    PROCEDURE show_load_report (p_username IN VARCHAR2);
END pkg_ui;
/

CREATE OR REPLACE PACKAGE BODY pkg_ui AS

    PROCEDURE banner (p_title IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
        DBMS_OUTPUT.PUT_LINE(p_title);
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
    END banner;

    PROCEDURE done (p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('[OK]    ' || p_msg);
    END done;

    PROCEDURE failed (p_msg IN VARCHAR2) IS
    BEGIN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('[ERROR] ' || p_msg);
    END failed;

    PROCEDURE show_menu IS
    BEGIN
        banner('FIA CIRCUIT SAFETY SYSTEM - ACTIONS (every call needs your username first)');
        DBMS_OUTPUT.PUT_LINE('Team safety officer / FIA admin');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.register_entry(user, race, driver, constructor, position, laps, status)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.log_pit_stop(user, race, driver, lap)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.report_breakdown(user, race, driver, category, severity, description)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.show_warnings(user, year)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.show_constructor_reliability(user, top)');
        DBMS_OUTPUT.PUT_LINE('Track inspector / FIA admin');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.inspect_circuit(user, circuit, severity, description)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.flag_circuit(user, circuit)');
        DBMS_OUTPUT.PUT_LINE('FIA admin only');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.approve_circuit(user, circuit)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.suspend_circuit(user, circuit, reason)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.set_season_lock(user, year, ''Y'' or ''N'')');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.override_result(user, result, new_status, note)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.set_user_status(user, target_user, ''ACTIVE'' or ''INACTIVE'')');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.show_history(user, top)');
        DBMS_OUTPUT.PUT_LINE('Every role');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.show_circuit_risk(user, top)');
        DBMS_OUTPUT.PUT_LINE('  pkg_ui.show_load_report(user)');
    END show_menu;

    PROCEDURE register_entry (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                              p_constructor_id IN NUMBER, p_position_order IN NUMBER,
                              p_laps_completed IN NUMBER, p_status_id IN NUMBER) IS
    BEGIN
        pkg_rules.add_race_result(p_username, p_race_id, p_driver_id, p_constructor_id,
                                  p_position_order, p_laps_completed, p_status_id);
        COMMIT;
        done('Entry registered: driver ' || p_driver_id || ' for constructor ' || p_constructor_id ||
             ' in race ' || p_race_id || '.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END register_entry;

    PROCEDURE log_pit_stop (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER, p_lap IN NUMBER) IS
    BEGIN
        pkg_rules.add_pit_stop(p_username, p_race_id, p_driver_id, p_lap);
        COMMIT;
        done('Pit stop logged: driver ' || p_driver_id || ', race ' || p_race_id || ', lap ' || p_lap || '.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END log_pit_stop;

    PROCEDURE inspect_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER,
                               p_severity IN VARCHAR2, p_description IN VARCHAR2) IS
    BEGIN
        pkg_ops.log_inspection(p_username, p_circuit_id, p_severity, p_description);
        COMMIT;
        done('Inspection report saved for circuit ' || p_circuit_id || ' (severity ' || UPPER(p_severity) || ').');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END inspect_circuit;

    PROCEDURE flag_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER) IS
    BEGIN
        pkg_ops.flag_circuit(p_username, p_circuit_id);
        COMMIT;
        done('Circuit ' || p_circuit_id || ' is now flagged HIGH_RISK.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END flag_circuit;

    PROCEDURE report_breakdown (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                                p_category IN VARCHAR2, p_severity IN VARCHAR2, p_description IN VARCHAR2) IS
    BEGIN
        pkg_ops.report_breakdown(p_username, p_race_id, p_driver_id, p_category, p_severity, p_description);
        COMMIT;
        done('Breakdown report saved: driver ' || p_driver_id || ', race ' || p_race_id ||
             ', ' || UPPER(p_category) || '.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END report_breakdown;

    PROCEDURE approve_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER) IS
    BEGIN
        pkg_ops.approve_circuit(p_username, p_circuit_id);
        COMMIT;
        done('Circuit ' || p_circuit_id || ' safety certification is APPROVED.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END approve_circuit;

    PROCEDURE suspend_circuit (p_username IN VARCHAR2, p_circuit_id IN NUMBER, p_reason IN VARCHAR2) IS
    BEGIN
        pkg_ops.suspend_circuit(p_username, p_circuit_id, p_reason);
        COMMIT;
        done('Circuit ' || p_circuit_id || ' safety certification is SUSPENDED.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END suspend_circuit;

    PROCEDURE set_season_lock (p_username IN VARCHAR2, p_year IN NUMBER, p_lock IN VARCHAR2) IS
    BEGIN
        pkg_ops.set_season_lock(p_username, p_year, p_lock);
        COMMIT;
        done('Season ' || p_year || ' lock flag set to ' || UPPER(p_lock) || '.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END set_season_lock;

    PROCEDURE override_result (p_username IN VARCHAR2, p_result_id IN NUMBER,
                               p_status_id IN NUMBER, p_note IN VARCHAR2) IS
    BEGIN
        pkg_ops.override_result_status(p_username, p_result_id, p_status_id, p_note);
        COMMIT;
        done('Result ' || p_result_id || ' overridden to status ' || p_status_id || '. The note is in the audit log.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END override_result;

    PROCEDURE set_user_status (p_username IN VARCHAR2, p_target IN VARCHAR2, p_status IN VARCHAR2) IS
    BEGIN
        pkg_ops.set_user_status(p_username, p_target, p_status);
        COMMIT;
        done('Account ' || LOWER(TRIM(p_target)) || ' is now ' || UPPER(p_status) || '.');
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END set_user_status;

    PROCEDURE show_warnings (p_username IN VARCHAR2, p_year IN NUMBER DEFAULT 2023) IS
    BEGIN
        pkg_warnings.show_risk_warnings(p_username, p_year);
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END show_warnings;

    PROCEDURE show_circuit_risk (p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
        v_count NUMBER := 0;
    BEGIN
        pkg_security.check_access(p_username, 'VIEW_DATA');

        banner('CIRCUIT RISK REPORT');
        DBMS_OUTPUT.PUT_LINE('Circuits currently flagged HIGH_RISK:');
        FOR r IN (SELECT name, country, certification_status
                  FROM circuits
                  WHERE risk_status = 'HIGH_RISK'
                  ORDER BY name) LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.name, 40) || RPAD(NVL(r.country, '-'), 16) || r.certification_status);
        END LOOP;
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  (none)');
        END IF;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('Highest collision rates, seasons 1950-2022, circuits with at least 5 races:');
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD('Circuit', 40) || RPAD('Races', 8) || RPAD('Collisions', 12) || 'Rate');
        FOR r IN (SELECT circuit_name, races_held, collisions, collision_rate_pct
                  FROM v_q1_circuit_collisions
                  WHERE races_held >= 5
                  ORDER BY collision_rate_pct DESC
                  FETCH FIRST p_top ROWS ONLY) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.circuit_name, 40) || RPAD(r.races_held, 8) ||
                                 RPAD(r.collisions, 12) || TO_CHAR(r.collision_rate_pct, 'FM990.0') || '%');
        END LOOP;
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END show_circuit_risk;

    PROCEDURE show_constructor_reliability (p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
        v_cons  app_users.constructor_id%TYPE;
        v_count NUMBER := 0;
    BEGIN
        pkg_security.check_access(p_username, 'VIEW_RELIABILITY');

        SELECT constructor_id INTO v_cons
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));

        banner('CONSTRUCTOR RELIABILITY, seasons 2018-2022 (mechanical failures per 100 entries)');
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD('Constructor', 30) || RPAD('Entries', 10) || RPAD('Failures', 10) || 'Rate');
        FOR r IN (SELECT constructor_name,
                         SUM(entries) AS total_entries,
                         SUM(mechanical_failures) AS total_failures,
                         ROUND(100 * SUM(mechanical_failures) / SUM(entries), 1) AS fail_rate
                  FROM v_q2_constructor_failures
                  WHERE season_year BETWEEN 2018 AND 2022
                    AND (v_cons IS NULL OR constructor_id = v_cons)
                  GROUP BY constructor_id, constructor_name
                  HAVING SUM(entries) >= 20
                  ORDER BY fail_rate DESC
                  FETCH FIRST p_top ROWS ONLY) LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.constructor_name, 30) || RPAD(r.total_entries, 10) ||
                                 RPAD(r.total_failures, 10) || TO_CHAR(r.fail_rate, 'FM990.0'));
        END LOOP;
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  (no data for this user)');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END show_constructor_reliability;

    PROCEDURE show_history (p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
        v_count NUMBER := 0;
    BEGIN
        pkg_security.check_access(p_username, 'MANAGE_USER');

        banner('HISTORY OF CHANGES, latest first');
        FOR r IN (SELECT changed_at, changed_by, action_type, table_name, record_key, audit_note
                  FROM audit_log
                  ORDER BY audit_id DESC
                  FETCH FIRST p_top ROWS ONLY) LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.changed_at, 'YYYY-MM-DD HH24:MI') || '  ' ||
                                 RPAD(r.changed_by, 14) || RPAD(r.action_type, 10) ||
                                 RPAD(r.table_name, 14) || RPAD(NVL(r.record_key, '-'), 8) ||
                                 NVL(r.audit_note, ''));
        END LOOP;
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no changes recorded yet)');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END show_history;

    PROCEDURE show_load_report (p_username IN VARCHAR2) IS
        v_count NUMBER := 0;
    BEGIN
        pkg_security.check_access(p_username, 'VIEW_DATA');

        banner('DATA LOAD REPORT');
        DBMS_OUTPUT.PUT_LINE(RPAD('Source', 20) || RPAD('Staged', 10) || RPAD('Loaded', 10) ||
                             RPAD('Rejected', 10) || 'Flagged');
        FOR r IN (SELECT source_file, rows_staged, rows_loaded, rows_rejected, rows_flagged
                  FROM load_log
                  ORDER BY log_id) LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.source_file, 20) || RPAD(r.rows_staged, 10) || RPAD(r.rows_loaded, 10) ||
                                 RPAD(r.rows_rejected, 10) || r.rows_flagged);
        END LOOP;
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no load has been logged)');
        END IF;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('Rejected rows kept with their reason:');
        FOR r IN (SELECT source_file, COUNT(*) AS n
                  FROM rejected_rows
                  GROUP BY source_file
                  ORDER BY source_file) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.source_file, 20) || r.n || ' row(s)');
        END LOOP;
    EXCEPTION
        WHEN OTHERS THEN
            failed(SQLERRM);
    END show_load_report;

END pkg_ui;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'PKG_UI'
ORDER BY object_type;
