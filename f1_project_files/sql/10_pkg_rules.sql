CREATE OR REPLACE PACKAGE pkg_rules AS

    e_team_limit    EXCEPTION;
    e_bad_pit_lap   EXCEPTION;
    e_invalid_entry EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_team_limit, -20020);
    PRAGMA EXCEPTION_INIT(e_bad_pit_lap, -20021);
    PRAGMA EXCEPTION_INIT(e_invalid_entry, -20022);

    PROCEDURE add_race_result (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                               p_constructor_id IN NUMBER, p_position_order IN NUMBER,
                               p_laps_completed IN NUMBER, p_status_id IN NUMBER);

    PROCEDURE add_pit_stop (p_username IN VARCHAR2, p_race_id IN NUMBER,
                            p_driver_id IN NUMBER, p_lap IN NUMBER);

END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules AS

    c_max_drivers CONSTANT NUMBER := 2;

    PROCEDURE add_race_result (p_username IN VARCHAR2, p_race_id IN NUMBER, p_driver_id IN NUMBER,
                               p_constructor_id IN NUMBER, p_position_order IN NUMBER,
                               p_laps_completed IN NUMBER, p_status_id IN NUMBER) IS
        v_count     NUMBER;
        v_drivers   NUMBER;
        v_role      roles.role_name%TYPE;
        v_user_cons app_users.constructor_id%TYPE;
        v_new_id    race_results.result_id%TYPE;
    BEGIN
        pkg_security.check_access(p_username, 'REGISTER_ENTRY');

        SELECT r.role_name, u.constructor_id INTO v_role, v_user_cons
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
        WHERE LOWER(u.username) = LOWER(TRIM(p_username));

        IF v_role = 'TEAM_SAFETY_OFFICER' AND NVL(v_user_cons, -1) <> p_constructor_id THEN
            RAISE_APPLICATION_ERROR(-20022, 'Entry rejected: a team safety officer can only register entries for their own constructor.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM races WHERE race_id = p_race_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20022, 'Entry rejected: race ' || p_race_id || ' does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM drivers WHERE driver_id = p_driver_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20022, 'Entry rejected: driver ' || p_driver_id || ' does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM constructors WHERE constructor_id = p_constructor_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20022, 'Entry rejected: constructor ' || p_constructor_id || ' does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM status_codes WHERE status_id = p_status_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20022, 'Entry rejected: status ' || p_status_id || ' does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM race_results
        WHERE race_id = p_race_id AND driver_id = p_driver_id;
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20022, 'Entry rejected: driver ' || p_driver_id || ' already has a result in race ' || p_race_id || '.');
        END IF;

        SELECT COUNT(DISTINCT driver_id) INTO v_drivers FROM race_results
        WHERE race_id = p_race_id AND constructor_id = p_constructor_id;
        IF v_drivers >= c_max_drivers THEN
            RAISE_APPLICATION_ERROR(-20020, 'Rule iii violated: constructor ' || p_constructor_id || ' already has ' || c_max_drivers || ' drivers registered in race ' || p_race_id || '.');
        END IF;

        SELECT NVL(MAX(result_id), 0) + 1 INTO v_new_id FROM race_results;

        INSERT INTO race_results (result_id, race_id, driver_id, constructor_id,
                                  position_order, laps_completed, status_id)
        VALUES (v_new_id, p_race_id, p_driver_id, p_constructor_id,
                p_position_order, p_laps_completed, p_status_id);
    END add_race_result;

    PROCEDURE add_pit_stop (p_username IN VARCHAR2, p_race_id IN NUMBER,
                            p_driver_id IN NUMBER, p_lap IN NUMBER) IS
        v_laps   race_results.laps_completed%TYPE;
        v_next   pit_stops.stop_no%TYPE;
    BEGIN
        pkg_security.check_access(p_username, 'LOG_PIT_INCIDENT');

        SELECT MAX(laps_completed) INTO v_laps FROM race_results
        WHERE race_id = p_race_id AND driver_id = p_driver_id;

        IF v_laps IS NULL THEN
            RAISE_APPLICATION_ERROR(-20022, 'Pit stop rejected: driver ' || p_driver_id || ' has no recorded laps in race ' || p_race_id || '.');
        END IF;

        IF p_lap IS NULL OR p_lap < 1 OR p_lap > v_laps THEN
            RAISE_APPLICATION_ERROR(-20021, 'Rule iv violated: pit stop lap ' || NVL(TO_CHAR(p_lap), 'NULL') || ' must be greater than 0 and not exceed the ' || v_laps || ' laps completed by the driver.');
        END IF;

        SELECT NVL(MAX(stop_no), 0) + 1 INTO v_next FROM pit_stops
        WHERE race_id = p_race_id AND driver_id = p_driver_id;

        INSERT INTO pit_stops (race_id, driver_id, stop_no, lap)
        VALUES (p_race_id, p_driver_id, v_next, p_lap);
    END add_pit_stop;

END pkg_rules;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'PKG_RULES'
ORDER BY object_type;
