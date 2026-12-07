-- ===========================================
-- PACKAGE : pkg_bikeflow
-- Phase   : 4 - business rules, one procedure per user action
-- Rules   : R1 to R6 (security through pkg_security)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE pkg_bikeflow AS
    -- RIDER
    PROCEDURE rent_bike(p_username   IN  VARCHAR2,
                        p_station_id IN  VARCHAR2,
                        p_bike_code  IN  VARCHAR2 DEFAULT NULL,
                        p_rental_id  OUT rentals.rental_id%TYPE);

    PROCEDURE return_bike(p_username   IN  VARCHAR2,
                          p_station_id IN  VARCHAR2,
                          p_ended_at   IN  TIMESTAMP DEFAULT NULL,   -- NULL = now
                          p_rental_id  OUT rentals.rental_id%TYPE);
    -- TECHNICIAN
    PROCEDURE mark_broken  (p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                            p_notes IN VARCHAR2 DEFAULT NULL);
    PROCEDURE mark_repaired(p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                            p_notes IN VARCHAR2 DEFAULT NULL);
    -- MANAGER
    PROCEDURE change_capacity(p_username IN VARCHAR2, p_station_id IN VARCHAR2,
                              p_new_capacity IN NUMBER);
    PROCEDURE add_account(p_username     IN VARCHAR2,
                          p_new_username IN VARCHAR2,
                          p_full_name    IN VARCHAR2,
                          p_email        IN VARCHAR2,
                          p_role_name    IN VARCHAR2);
    PROCEDURE set_account_status(p_username        IN VARCHAR2,
                                 p_target_username IN VARCHAR2,
                                 p_active          IN CHAR);     -- 'Y' or 'N'
END pkg_bikeflow;
/

CREATE OR REPLACE PACKAGE BODY pkg_bikeflow AS

    -- private: read and lock one station, with a clear error if missing or closed
    FUNCTION get_station(p_station_id IN VARCHAR2) RETURN stations%ROWTYPE IS
        v_station stations%ROWTYPE;
    BEGIN
        SELECT * INTO v_station
        FROM   stations
        WHERE  station_id = TRIM(p_station_id)
        FOR UPDATE;

        IF v_station.is_active <> 'Y' THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   'station ' || v_station.station_name || ' is closed');
        END IF;
        RETURN v_station;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pkg_errors.raise_error(pkg_errors.c_err_not_found, 'station ' || p_station_id);
    END get_station;

    -- private: read and lock one bike
    FUNCTION get_bike(p_bike_code IN VARCHAR2) RETURN bikes%ROWTYPE IS
        v_bike bikes%ROWTYPE;
    BEGIN
        SELECT * INTO v_bike
        FROM   bikes
        WHERE  bike_code = UPPER(TRIM(p_bike_code))
        FOR UPDATE;
        RETURN v_bike;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pkg_errors.raise_error(pkg_errors.c_err_not_found, 'bike ' || p_bike_code);
    END get_bike;

    PROCEDURE rent_bike(p_username   IN  VARCHAR2,
                        p_station_id IN  VARCHAR2,
                        p_bike_code  IN  VARCHAR2 DEFAULT NULL,
                        p_rental_id  OUT rentals.rental_id%TYPE) IS
        v_user_id app_users.user_id%TYPE;
        v_station stations%ROWTYPE;
        v_bike    bikes%ROWTYPE;
        v_active  PLS_INTEGER;
    BEGIN
        -- R1 + R6
        v_user_id := pkg_security.check_access(p_username, 'RENT_BIKE');

        -- R3: one active rental per rider
        SELECT COUNT(*) INTO v_active
        FROM   rentals
        WHERE  user_id = v_user_id
        AND    status  = 'ACTIVE';

        IF v_active > 0 THEN
            pkg_errors.raise_error(pkg_errors.c_err_active_rental,
                                   p_username || ' must return the current bike first');
        END IF;

        v_station := get_station(p_station_id);

        IF p_bike_code IS NULL THEN
            -- R4: cannot rent from an empty station
            IF v_station.docked_bikes = 0 THEN
                pkg_errors.raise_error(pkg_errors.c_err_station_empty,
                                       v_station.station_name || ' has 0 bikes');
            END IF;

            BEGIN
                SELECT * INTO v_bike
                FROM   bikes
                WHERE  station_id = v_station.station_id
                AND    status     = 'AVAILABLE'
                AND    ROWNUM     = 1
                FOR UPDATE;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    pkg_errors.raise_error(pkg_errors.c_err_station_empty,
                                           v_station.station_name || ' has only broken bikes');
            END;
        ELSE
            v_bike := get_bike(p_bike_code);

            -- R2: a broken bike cannot be rented
            IF v_bike.status = 'BROKEN' THEN
                pkg_errors.raise_error(pkg_errors.c_err_bike_broken,
                                       'bike ' || v_bike.bike_code || ' is BROKEN');
            ELSIF v_bike.status = 'IN_USE'
                  OR NVL(v_bike.station_id, '-') <> v_station.station_id THEN
                pkg_errors.raise_error(pkg_errors.c_err_bike_not_available,
                                       'bike ' || v_bike.bike_code || ' is not parked at ' ||
                                       v_station.station_name);
            END IF;
        END IF;

        INSERT INTO rentals (user_id, bike_id, start_station_id)
        VALUES (v_user_id, v_bike.bike_id, v_station.station_id)
        RETURNING rental_id INTO p_rental_id;

        COMMIT;
    END rent_bike;

    PROCEDURE return_bike(p_username   IN  VARCHAR2,
                          p_station_id IN  VARCHAR2,
                          p_ended_at   IN  TIMESTAMP DEFAULT NULL,
                          p_rental_id  OUT rentals.rental_id%TYPE) IS
        v_user_id app_users.user_id%TYPE;
        v_rental  rentals%ROWTYPE;
        v_station stations%ROWTYPE;
        v_end     TIMESTAMP := NVL(p_ended_at, SYSTIMESTAMP);
    BEGIN
        -- R1 + R6
        v_user_id := pkg_security.check_access(p_username, 'RETURN_BIKE');

        BEGIN
            SELECT * INTO v_rental
            FROM   rentals
            WHERE  user_id = v_user_id
            AND    status  = 'ACTIVE'
            FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                pkg_errors.raise_error(pkg_errors.c_err_not_found,
                                       p_username || ' has no active rental');
        END;

        v_station := get_station(p_station_id);

        -- R4: a station cannot go over its capacity
        IF v_station.docked_bikes >= v_station.capacity THEN
            pkg_errors.raise_error(pkg_errors.c_err_station_full,
                                   v_station.station_name || ' has ' || v_station.docked_bikes ||
                                   ' of ' || v_station.capacity || ' docks used');
        END IF;

        -- R5: a ride must end after it starts
        IF v_end <= v_rental.started_at THEN
            pkg_errors.raise_error(pkg_errors.c_err_bad_ride_time,
                                   'end ' || TO_CHAR(v_end, 'YYYY-MM-DD HH24:MI:SS') ||
                                   ' is not after start ' ||
                                   TO_CHAR(v_rental.started_at, 'YYYY-MM-DD HH24:MI:SS'));
        END IF;

        UPDATE rentals
        SET    end_station_id = v_station.station_id,
               ended_at       = v_end,
               status         = 'COMPLETED'
        WHERE  rental_id = v_rental.rental_id;

        p_rental_id := v_rental.rental_id;
        COMMIT;
    END return_bike;

    PROCEDURE mark_broken(p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                          p_notes IN VARCHAR2 DEFAULT NULL) IS
        v_tech_id app_users.user_id%TYPE;
        v_bike    bikes%ROWTYPE;
    BEGIN
        v_tech_id := pkg_security.check_access(p_username, 'MARK_BROKEN');
        v_bike    := get_bike(p_bike_code);

        IF v_bike.status = 'IN_USE' THEN
            pkg_errors.raise_error(pkg_errors.c_err_bike_not_available,
                                   'bike ' || v_bike.bike_code || ' is being ridden, mark it after return');
        ELSIF v_bike.status = 'BROKEN' THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   'bike ' || v_bike.bike_code || ' is already BROKEN');
        END IF;

        INSERT INTO repair_log (bike_id, technician_id, action, notes)
        VALUES (v_bike.bike_id, v_tech_id, 'BROKEN', p_notes);

        COMMIT;
    END mark_broken;

    PROCEDURE mark_repaired(p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                            p_notes IN VARCHAR2 DEFAULT NULL) IS
        v_tech_id app_users.user_id%TYPE;
        v_bike    bikes%ROWTYPE;
    BEGIN
        v_tech_id := pkg_security.check_access(p_username, 'MARK_REPAIRED');
        v_bike    := get_bike(p_bike_code);

        IF v_bike.status <> 'BROKEN' THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   'bike ' || v_bike.bike_code || ' is ' || v_bike.status ||
                                   ', only a BROKEN bike can be repaired');
        END IF;

        INSERT INTO repair_log (bike_id, technician_id, action, notes)
        VALUES (v_bike.bike_id, v_tech_id, 'REPAIRED', p_notes);

        COMMIT;
    END mark_repaired;

    PROCEDURE change_capacity(p_username IN VARCHAR2, p_station_id IN VARCHAR2,
                              p_new_capacity IN NUMBER) IS
        v_user_id app_users.user_id%TYPE;
        v_station stations%ROWTYPE;
    BEGIN
        -- R6: only a manager
        v_user_id := pkg_security.check_access(p_username, 'CHANGE_CAPACITY');

        IF p_new_capacity IS NULL OR p_new_capacity <= 0 OR p_new_capacity > 999
           OR p_new_capacity <> TRUNC(p_new_capacity) THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   'capacity must be a whole number between 1 and 999');
        END IF;

        v_station := get_station(p_station_id);

        -- R4: capacity cannot go below the bikes already docked
        IF p_new_capacity < v_station.docked_bikes THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   v_station.station_name || ' has ' || v_station.docked_bikes ||
                                   ' bikes docked, capacity cannot be ' || p_new_capacity);
        END IF;

        UPDATE stations
        SET    capacity = p_new_capacity
        WHERE  station_id = v_station.station_id;

        COMMIT;
    END change_capacity;

    PROCEDURE add_account(p_username     IN VARCHAR2,
                          p_new_username IN VARCHAR2,
                          p_full_name    IN VARCHAR2,
                          p_email        IN VARCHAR2,
                          p_role_name    IN VARCHAR2) IS
        v_user_id app_users.user_id%TYPE;
        v_role_id roles.role_id%TYPE;
        v_name    app_users.username%TYPE := LOWER(TRIM(p_new_username));
    BEGIN
        -- R6: only a manager
        v_user_id := pkg_security.check_access(p_username, 'ADD_ACCOUNT');

        IF v_name IS NULL OR LENGTH(v_name) < 3 OR TRIM(p_full_name) IS NULL THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   'username (3+ characters) and full name are required');
        END IF;

        BEGIN
            SELECT role_id INTO v_role_id FROM roles WHERE role_name = UPPER(TRIM(p_role_name));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                       'role ' || p_role_name || ' does not exist');
        END;

        INSERT INTO app_users (username, full_name, email, role_id)
        VALUES (v_name, TRIM(p_full_name), LOWER(TRIM(p_email)), v_role_id);

        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   'username ' || v_name || ' or its e-mail is already used');
    END add_account;

    PROCEDURE set_account_status(p_username        IN VARCHAR2,
                                 p_target_username IN VARCHAR2,
                                 p_active          IN CHAR) IS
        v_user_id   app_users.user_id%TYPE;
        v_target_id app_users.user_id%TYPE;
        v_action    VARCHAR2(30);
    BEGIN
        v_action := CASE UPPER(p_active)
                        WHEN 'N' THEN 'DEACTIVATE_ACCOUNT'
                        WHEN 'Y' THEN 'ACTIVATE_ACCOUNT'
                    END;
        IF v_action IS NULL THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value, 'status must be Y or N');
        END IF;

        -- R6: only a manager
        v_user_id := pkg_security.check_access(p_username, v_action);

        BEGIN
            SELECT user_id INTO v_target_id
            FROM   app_users
            WHERE  username = LOWER(TRIM(p_target_username));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                pkg_errors.raise_error(pkg_errors.c_err_user_not_found,
                                       'username ' || p_target_username);
        END;

        IF v_target_id = v_user_id AND UPPER(p_active) = 'N' THEN
            pkg_errors.raise_error(pkg_errors.c_err_invalid_value,
                                   'a manager cannot deactivate their own account');
        END IF;

        UPDATE app_users
        SET    is_active = UPPER(p_active)
        WHERE  user_id = v_target_id;

        COMMIT;
    END set_account_status;

END pkg_bikeflow;
/

-- compile check: must return no rows
SELECT name, type, line, position, text
FROM   user_errors
WHERE  name IN ('PKG_SECURITY', 'PKG_BIKEFLOW')
ORDER  BY name, type, sequence;