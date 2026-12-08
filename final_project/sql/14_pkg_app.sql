-- ===========================================
-- SCRIPT  : 14_pkg_app.sql
-- Phase   : 7 - easy way to use the system (Option B: PL/SQL interface)
-- Objects : pkg_app (one procedure per user action, DBMS_OUTPUT results)
-- Rules   : every action goes through pkg_security (R1, R6) and pkg_bikeflow (R2 to R5)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- every role may look at a station before renting / returning / repairing
MERGE INTO role_permissions p
USING (SELECT role_id, 'VIEW_STATION' AS action_code FROM roles) s
ON (p.role_id = s.role_id AND p.action_code = s.action_code)
WHEN NOT MATCHED THEN INSERT (role_id, action_code) VALUES (s.role_id, s.action_code);
COMMIT;

-- ===========================================
-- PACKAGE : pkg_app
-- Phase   : 7 - one procedure per user action
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE PACKAGE pkg_app AS
    -- everyone
    PROCEDURE help(p_username IN VARCHAR2);
    PROCEDURE station_status(p_username IN VARCHAR2, p_station_id IN VARCHAR2);
    -- RIDER
    PROCEDURE rent_bike(p_username IN VARCHAR2, p_station_id IN VARCHAR2,
                        p_bike_code IN VARCHAR2 DEFAULT NULL);
    PROCEDURE return_bike(p_username IN VARCHAR2, p_station_id IN VARCHAR2);
    PROCEDURE my_trips(p_username IN VARCHAR2);
    -- TECHNICIAN
    PROCEDURE report_broken(p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                            p_notes IN VARCHAR2 DEFAULT NULL);
    PROCEDURE report_repaired(p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                              p_notes IN VARCHAR2 DEFAULT NULL);
    PROCEDURE repair_history(p_username IN VARCHAR2, p_bike_code IN VARCHAR2 DEFAULT NULL);
    -- MANAGER
    PROCEDURE add_account(p_username IN VARCHAR2, p_new_username IN VARCHAR2,
                          p_full_name IN VARCHAR2, p_email IN VARCHAR2, p_role_name IN VARCHAR2);
    PROCEDURE deactivate_account(p_username IN VARCHAR2, p_target_username IN VARCHAR2);
    PROCEDURE activate_account(p_username IN VARCHAR2, p_target_username IN VARCHAR2);
    PROCEDURE change_capacity(p_username IN VARCHAR2, p_station_id IN VARCHAR2,
                              p_new_capacity IN NUMBER);
    PROCEDURE open_alerts(p_username IN VARCHAR2);
    PROCEDURE report_busiest_stations(p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
    PROCEDURE report_peak_hours(p_username IN VARCHAR2);
    PROCEDURE report_member_vs_casual(p_username IN VARCHAR2);
    PROCEDURE report_stations_running_low(p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
    PROCEDURE report_ride_length(p_username IN VARCHAR2);
    PROCEDURE report_forecast(p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
    PROCEDURE report_load(p_username IN VARCHAR2);
END pkg_app;
/

CREATE OR REPLACE PACKAGE BODY pkg_app AS

    -- ---------- private display helpers ----------
    PROCEDURE p(p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_text);
    END p;

    PROCEDURE line IS
    BEGIN
        p(RPAD('-', 72, '-'));
    END line;

    PROCEDURE title(p_title IN VARCHAR2, p_user IN VARCHAR2) IS
    BEGIN
        p(RPAD('=', 72, '='));
        p(' BIKEFLOW | ' || p_title);
        p(' user: ' || LOWER(p_user) || ' | ' || TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI'));
        p(RPAD('=', 72, '='));
    END title;

    PROCEDURE ok(p_msg IN VARCHAR2) IS
    BEGIN
        p('OK     : ' || p_msg);
    END ok;

    -- shows only the first line of the error (no ORA-06512 stack)
    PROCEDURE fail(p_errm IN VARCHAR2) IS
    BEGIN
        p('ERROR  : ' || REGEXP_SUBSTR(p_errm, '[^' || CHR(10) || ']+'));
        p('         Nothing was changed.');
    END fail;

    PROCEDURE done IS
    BEGIN
        pkg_security.clear_current_user;
        p(RPAD('=', 72, '='));
    END done;

    FUNCTION num(p_value IN NUMBER, p_width IN PLS_INTEGER DEFAULT 9) RETURN VARCHAR2 IS
    BEGIN
        IF p_value = TRUNC(p_value) THEN
            RETURN LPAD(TRIM(TO_CHAR(p_value, '999,999,990')), p_width);
        END IF;
        RETURN LPAD(TRIM(TO_CHAR(p_value, '999,999,990.0')), p_width);
    END num;
    -- ---------- everyone ----------
    PROCEDURE help(p_username IN VARCHAR2) IS
        v_role roles.role_name%TYPE;
    BEGIN
        title('WHAT CAN I DO?', p_username);

        SELECT r.role_name INTO v_role
        FROM   app_users u
        JOIN   roles r ON r.role_id = u.role_id
        WHERE  u.username = LOWER(TRIM(p_username));

        p('Role: ' || v_role);
        line;
        FOR r IN (SELECT pr.action_code
                  FROM   role_permissions pr
                  JOIN   roles ro ON ro.role_id = pr.role_id
                  WHERE  ro.role_name = v_role
                  ORDER  BY pr.action_code) LOOP
            p('  ' || RPAD(r.action_code, 20) || '-> ' ||
              CASE r.action_code
                  WHEN 'RENT_BIKE'          THEN 'pkg_app.rent_bike(user, station_id [, bike_code])'
                  WHEN 'RETURN_BIKE'        THEN 'pkg_app.return_bike(user, station_id)'
                  WHEN 'VIEW_OWN_TRIPS'     THEN 'pkg_app.my_trips(user)'
                  WHEN 'VIEW_STATION'       THEN 'pkg_app.station_status(user, station_id)'
                  WHEN 'MARK_BROKEN'        THEN 'pkg_app.report_broken(user, bike_code [, notes])'
                  WHEN 'MARK_REPAIRED'      THEN 'pkg_app.report_repaired(user, bike_code [, notes])'
                  WHEN 'VIEW_REPAIRS'       THEN 'pkg_app.repair_history(user [, bike_code])'
                  WHEN 'ADD_ACCOUNT'        THEN 'pkg_app.add_account(user, new_user, name, email, role)'
                  WHEN 'DEACTIVATE_ACCOUNT' THEN 'pkg_app.deactivate_account(user, target_user)'
                  WHEN 'ACTIVATE_ACCOUNT'   THEN 'pkg_app.activate_account(user, target_user)'
                  WHEN 'CHANGE_CAPACITY'    THEN 'pkg_app.change_capacity(user, station_id, capacity)'
                  WHEN 'VIEW_REPORTS'       THEN 'pkg_app.report_... / open_alerts / report_load'
                  WHEN 'VIEW_PREDICTIONS'   THEN 'pkg_app.report_forecast(user [, top])'
                  ELSE '-'
              END);
        END LOOP;
        done;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            fail('User not found: ' || p_username);
            done;
    END help;

    PROCEDURE station_status(p_username IN VARCHAR2, p_station_id IN VARCHAR2) IS
        v_id        app_users.user_id%TYPE;
        v_station   stations%ROWTYPE;
        v_available PLS_INTEGER;
        v_broken    PLS_INTEGER;
    BEGIN
        title('STATION STATUS', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_STATION');

        BEGIN
            SELECT * INTO v_station FROM stations WHERE station_id = TRIM(p_station_id);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                pkg_errors.raise_error(pkg_errors.c_err_not_found, 'station ' || p_station_id);
        END;

        SELECT COUNT(CASE WHEN status = 'AVAILABLE' THEN 1 END),
               COUNT(CASE WHEN status = 'BROKEN'    THEN 1 END)
        INTO   v_available, v_broken
        FROM   bikes
        WHERE  station_id = v_station.station_id;

        p('Station     : ' || v_station.station_id || ' - ' || v_station.station_name);
        p('Docks       : ' || v_station.docked_bikes || ' used of ' || v_station.capacity ||
          ' (' || (v_station.capacity - v_station.docked_bikes) || ' free)');
        p('Bikes       : ' || v_available || ' available, ' || v_broken || ' broken');
        p('Low limit   : ' || v_station.low_stock_limit);
        line;
        FOR a IN (SELECT alert_type, message FROM station_alerts
                  WHERE  station_id = v_station.station_id AND is_resolved = 'N'
                  ORDER  BY alert_id) LOOP
            p('ALERT ' || RPAD(a.alert_type, 12) || a.message);
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END station_status;

    -- ---------- RIDER ----------
    PROCEDURE rent_bike(p_username IN VARCHAR2, p_station_id IN VARCHAR2,
                        p_bike_code IN VARCHAR2 DEFAULT NULL) IS
        v_rental rentals.rental_id%TYPE;
        v_info   VARCHAR2(400);
        v_left   stations.docked_bikes%TYPE;
    BEGIN
        title('RENT A BIKE', p_username);
        pkg_bikeflow.rent_bike(p_username, p_station_id, p_bike_code, v_rental);

        SELECT 'rental ' || r.rental_id || ' | bike ' || b.bike_code || ' (' || t.type_code ||
               ') | from ' || s.station_name || ' at ' || TO_CHAR(r.started_at, 'HH24:MI:SS'),
               s.docked_bikes
        INTO   v_info, v_left
        FROM   rentals r
        JOIN   bikes b      ON b.bike_id      = r.bike_id
        JOIN   bike_types t ON t.bike_type_id = b.bike_type_id
        JOIN   stations s   ON s.station_id   = r.start_station_id
        WHERE  r.rental_id = v_rental;

        ok(v_info);
        ok('bikes left at this station: ' || v_left);
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END rent_bike;

    PROCEDURE return_bike(p_username IN VARCHAR2, p_station_id IN VARCHAR2) IS
        v_rental rentals.rental_id%TYPE;
        v_info   VARCHAR2(400);
    BEGIN
        title('RETURN A BIKE', p_username);
        pkg_bikeflow.return_bike(p_username, p_station_id, NULL, v_rental);

        SELECT 'rental ' || r.rental_id || ' | bike ' || b.bike_code || ' | ' ||
               s1.station_name || ' -> ' || s2.station_name || ' | ' || r.duration_min || ' min'
        INTO   v_info
        FROM   rentals r
        JOIN   bikes b     ON b.bike_id     = r.bike_id
        JOIN   stations s1 ON s1.station_id = r.start_station_id
        JOIN   stations s2 ON s2.station_id = r.end_station_id
        WHERE  r.rental_id = v_rental;

        ok(v_info);
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END return_bike;

    PROCEDURE my_trips(p_username IN VARCHAR2) IS
        v_user_id app_users.user_id%TYPE;
        v_count   PLS_INTEGER := 0;
    BEGIN
        title('MY TRIPS', p_username);
        v_user_id := pkg_security.check_access(p_username, 'VIEW_OWN_TRIPS');

        p(RPAD('ID', 6) || RPAD('From', 28) || RPAD('To', 28) || LPAD('Min', 7) || '  Status');
        line;
        FOR r IN (SELECT r.rental_id, s1.station_name AS from_name,
                         NVL(s2.station_name, '(riding)') AS to_name,
                         r.duration_min, r.status
                  FROM   rentals r
                  JOIN   stations s1 ON s1.station_id = r.start_station_id
                  LEFT JOIN stations s2 ON s2.station_id = r.end_station_id
                  WHERE  r.user_id = v_user_id                 -- only this rider's trips
                  ORDER  BY r.rental_id DESC
                  FETCH FIRST 10 ROWS ONLY) LOOP
            p(RPAD(r.rental_id, 6) || RPAD(SUBSTR(r.from_name, 1, 27), 28) ||
              RPAD(SUBSTR(r.to_name, 1, 27), 28) || LPAD(NVL(TO_CHAR(r.duration_min), '-'), 7) ||
              '  ' || r.status);
            v_count := v_count + 1;
        END LOOP;
        IF v_count = 0 THEN
            p('No trips yet.');
        END IF;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END my_trips;

    -- ---------- TECHNICIAN ----------
    PROCEDURE report_broken(p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                            p_notes IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        title('REPORT A BROKEN BIKE', p_username);
        pkg_bikeflow.mark_broken(p_username, p_bike_code, p_notes);
        ok('bike ' || UPPER(p_bike_code) || ' is now BROKEN and cannot be rented');
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END report_broken;

    PROCEDURE report_repaired(p_username IN VARCHAR2, p_bike_code IN VARCHAR2,
                              p_notes IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        title('REPORT A REPAIRED BIKE', p_username);
        pkg_bikeflow.mark_repaired(p_username, p_bike_code, p_notes);
        ok('bike ' || UPPER(p_bike_code) || ' is AVAILABLE again');
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END report_repaired;

    PROCEDURE repair_history(p_username IN VARCHAR2, p_bike_code IN VARCHAR2 DEFAULT NULL) IS
        v_id    app_users.user_id%TYPE;
        v_count PLS_INTEGER := 0;
    BEGIN
        title('REPAIR HISTORY', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPAIRS');

        p(RPAD('When', 18) || RPAD('Bike', 10) || RPAD('Action', 10) || RPAD('By', 14) || 'Notes');
        line;
        FOR r IN (SELECT l.action_at, b.bike_code, l.action, u.username, l.notes
                  FROM   repair_log l
                  JOIN   bikes b     ON b.bike_id = l.bike_id
                  JOIN   app_users u ON u.user_id = l.technician_id
                  WHERE  p_bike_code IS NULL OR b.bike_code = UPPER(TRIM(p_bike_code))
                  ORDER  BY l.repair_id DESC
                  FETCH FIRST 15 ROWS ONLY) LOOP
            p(RPAD(TO_CHAR(r.action_at, 'YYYY-MM-DD HH24:MI'), 18) || RPAD(r.bike_code, 10) ||
              RPAD(r.action, 10) || RPAD(r.username, 14) || NVL(r.notes, '-'));
            v_count := v_count + 1;
        END LOOP;
        IF v_count = 0 THEN
            p('No repairs recorded.');
        END IF;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END repair_history;

    -- ---------- MANAGER ----------
    PROCEDURE add_account(p_username IN VARCHAR2, p_new_username IN VARCHAR2,
                          p_full_name IN VARCHAR2, p_email IN VARCHAR2, p_role_name IN VARCHAR2) IS
    BEGIN
        title('ADD AN ACCOUNT', p_username);
        pkg_bikeflow.add_account(p_username, p_new_username, p_full_name, p_email, p_role_name);
        ok('account ' || LOWER(p_new_username) || ' created as ' || UPPER(p_role_name));
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END add_account;

    PROCEDURE deactivate_account(p_username IN VARCHAR2, p_target_username IN VARCHAR2) IS
    BEGIN
        title('DEACTIVATE AN ACCOUNT', p_username);
        pkg_bikeflow.set_account_status(p_username, p_target_username, 'N');
        ok('account ' || LOWER(p_target_username) || ' is now INACTIVE and can do nothing');
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END deactivate_account;

    PROCEDURE activate_account(p_username IN VARCHAR2, p_target_username IN VARCHAR2) IS
    BEGIN
        title('ACTIVATE AN ACCOUNT', p_username);
        pkg_bikeflow.set_account_status(p_username, p_target_username, 'Y');
        ok('account ' || LOWER(p_target_username) || ' is ACTIVE');
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END activate_account;

    PROCEDURE change_capacity(p_username IN VARCHAR2, p_station_id IN VARCHAR2,
                              p_new_capacity IN NUMBER) IS
        v_old stations.capacity%TYPE;
    BEGIN
        title('CHANGE STATION CAPACITY', p_username);
        SELECT MAX(capacity) INTO v_old FROM stations WHERE station_id = TRIM(p_station_id);
        pkg_bikeflow.change_capacity(p_username, p_station_id, p_new_capacity);
        ok('station ' || p_station_id || ' capacity ' || v_old || ' -> ' || p_new_capacity);
        done;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            fail(SQLERRM);
            done;
    END change_capacity;

    PROCEDURE open_alerts(p_username IN VARCHAR2) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        title('OPEN ALERTS', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPORTS');

        FOR r IN (SELECT alert_type, COUNT(*) AS how_many
                  FROM   station_alerts WHERE is_resolved = 'N'
                  GROUP  BY alert_type ORDER BY alert_type) LOOP
            p(RPAD(r.alert_type, 14) || num(r.how_many, 6) || ' open');
        END LOOP;
        line;
        FOR r IN (SELECT alert_type, message FROM station_alerts
                  WHERE  is_resolved = 'N'
                  ORDER  BY alert_id DESC
                  FETCH FIRST 15 ROWS ONLY) LOOP
            p(RPAD(r.alert_type, 12) || r.message);
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END open_alerts;

    PROCEDURE report_busiest_stations(p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        title('Q1 - BUSIEST STATIONS (September 2026)', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPORTS');

        p(RPAD('#', 4) || RPAD('Station', 42) || LPAD('Out', 8) || LPAD('In', 8) || LPAD('Total', 9));
        line;
        FOR r IN (SELECT busy_rank, station_name, departures, arrivals, total_trips
                  FROM   v_q1_busiest_stations
                  WHERE  busy_rank <= p_top
                  ORDER  BY busy_rank) LOOP
            p(RPAD(r.busy_rank, 4) || RPAD(SUBSTR(r.station_name, 1, 41), 42) ||
              num(r.departures, 8) || num(r.arrivals, 8) || num(r.total_trips, 9));
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END report_busiest_stations;

    PROCEDURE report_peak_hours(p_username IN VARCHAR2) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        title('Q2 - PEAK HOURS (average trips per day)', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPORTS');

        p(RPAD('Hour', 6) || LPAD('Weekday', 9) || LPAD('Weekend', 9) || '  Weekday bar');
        line;
        FOR r IN (SELECT hour_of_day, avg_per_weekday, avg_per_weekend_day
                  FROM   v_q2_peak_hours ORDER BY hour_of_day) LOOP
            p(RPAD(LPAD(r.hour_of_day, 2, '0') || ':00', 6) ||
              num(r.avg_per_weekday, 9) || num(r.avg_per_weekend_day, 9) || '  ' ||
              RPAD('#', ROUND(r.avg_per_weekday / 100), '#'));
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END report_peak_hours;

    PROCEDURE report_member_vs_casual(p_username IN VARCHAR2) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        title('Q3 - MEMBERS vs CASUAL RIDERS', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPORTS');

        p(RPAD('Rider', 9) || LPAD('Trips', 9) || LPAD('Share%', 8) || LPAD('AvgMin', 8) ||
          LPAD('Median', 8) || LPAD('Ebike%', 8) || LPAD('Wkend%', 8) || LPAD('Round%', 8));
        line;
        FOR r IN (SELECT * FROM v_q3_member_vs_casual ORDER BY trips DESC) LOOP
            p(RPAD(r.rider_type, 9) || num(r.trips, 9) || num(r.share_pct, 8) ||
              num(r.avg_minutes, 8) || num(r.median_minutes, 8) || num(r.electric_pct, 8) ||
              num(r.weekend_pct, 8) || num(r.round_trip_pct, 8));
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END report_member_vs_casual;

    PROCEDURE report_stations_running_low(p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        title('Q4 - STATIONS THAT RUN LOW (net flow = in - out)', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPORTS');

        p(RPAD('Station', 36) || LPAD('Docks', 6) || LPAD('Net', 7) || LPAD('Net/day', 8) ||
          LPAD('DaysLow', 8) || '  Risk');
        line;
        FOR r IN (SELECT station_name, capacity, net_flow, avg_daily_net,
                         days_losing_bikes, risk_level
                  FROM   v_q4_stations_running_low
                  ORDER  BY net_flow
                  FETCH FIRST p_top ROWS ONLY) LOOP
            p(RPAD(SUBSTR(r.station_name, 1, 35), 36) || num(r.capacity, 6) ||
              num(r.net_flow, 7) || num(r.avg_daily_net, 8) || num(r.days_losing_bikes, 8) ||
              '  ' || r.risk_level);
        END LOOP;
        line;
        FOR r IN (SELECT risk_level, COUNT(*) AS how_many
                  FROM   v_q4_stations_running_low
                  GROUP  BY risk_level ORDER BY risk_level) LOOP
            p(RPAD(r.risk_level || ' risk stations', 22) || num(r.how_many, 6));
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END report_stations_running_low;

    PROCEDURE report_ride_length(p_username IN VARCHAR2) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        title('Q5 - RIDE LENGTH BY BIKE TYPE (minutes)', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPORTS');

        p(RPAD('Bike type', 15) || LPAD('Trips', 9) || LPAD('Avg', 7) || LPAD('Median', 8) ||
          LPAD('P90', 7) || LPAD('Member', 8) || LPAD('Casual', 8));
        line;
        FOR r IN (SELECT * FROM v_q5_duration_by_bike_type ORDER BY bike_type) LOOP
            p(RPAD(r.bike_type, 15) || num(r.trips, 9) || num(r.avg_minutes, 7) ||
              num(r.median_minutes, 8) || num(r.p90_minutes, 7) ||
              num(r.avg_member_minutes, 8) || num(r.avg_casual_minutes, 8));
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END report_ride_length;

    PROCEDURE report_forecast(p_username IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
        v_id   app_users.user_id%TYPE;
        v_best VARCHAR2(15);
    BEGIN
        title('FORECAST - RIDES NEXT WEEK (1-7 Oct)', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_PREDICTIONS');

        v_best := CASE WHEN pkg_prediction.mae('LINEAR_REG') < pkg_prediction.mae('MOVING_AVG')
                       THEN 'LINEAR_REG' ELSE 'MOVING_AVG' END;
        p('Method used : ' || v_best || ' (MAE ' || pkg_prediction.mae(v_best) ||
          ' vs ' || pkg_prediction.mae(CASE v_best WHEN 'MOVING_AVG' THEN 'LINEAR_REG'
                                                    ELSE 'MOVING_AVG' END) || ')');
        line;
        p(RPAD('Station', 40) || LPAD('Docks', 6) || LPAD('Week', 8) || LPAD('Per day', 9) || '  Warning');
        line;
        FOR r IN (SELECT f.station_id, f.station_name, f.capacity,
                         ROUND(SUM(f.predicted_rides)) AS week_rides,
                         ROUND(AVG(f.predicted_rides)) AS per_day
                  FROM   v_forecast_next_week f
                  WHERE  f.method = v_best
                  GROUP  BY f.station_id, f.station_name, f.capacity
                  ORDER  BY week_rides DESC
                  FETCH FIRST p_top ROWS ONLY) LOOP
            p(RPAD(SUBSTR(r.station_name, 1, 39), 40) || num(r.capacity, 6) ||
              num(r.week_rides, 8) || num(r.per_day, 9) ||
              CASE WHEN r.per_day >= pkg_prediction.c_alert_factor * r.capacity
                   THEN '  HIGH DEMAND' END);
        END LOOP;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END report_forecast;

    PROCEDURE report_load(p_username IN VARCHAR2) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        title('DATA LOAD REPORT', p_username);
        v_id := pkg_security.check_access(p_username, 'VIEW_REPORTS');
        pkg_data_load.print_load_report;
        done;
    EXCEPTION
        WHEN OTHERS THEN
            fail(SQLERRM);
            done;
    END report_load;

END pkg_app;
/

-- compile check: must return no rows
SELECT name, type, line, text
FROM   user_errors
WHERE  name IN ('PKG_APP', 'PKG_SECURITY')
ORDER  BY name, sequence;