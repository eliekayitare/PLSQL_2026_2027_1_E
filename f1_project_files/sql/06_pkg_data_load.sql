CREATE OR REPLACE PACKAGE pkg_data_load AS
    FUNCTION cln (p_text IN VARCHAR2) RETURN VARCHAR2;
    PROCEDURE load_reference;
    PROCEDURE load_results;
    PROCEDURE load_pit_stops;
    PROCEDURE run_all;
END pkg_data_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_data_load AS

    FUNCTION cln (p_text IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        IF p_text IS NULL OR TRIM(p_text) = '\N' THEN
            RETURN NULL;
        END IF;
        RETURN TRIM(p_text);
    END cln;

    PROCEDURE log_load (p_file IN VARCHAR2, p_staged IN NUMBER, p_loaded IN NUMBER,
                        p_rejected IN NUMBER, p_flagged IN NUMBER) IS
    BEGIN
        INSERT INTO load_log (source_file, rows_staged, rows_loaded, rows_rejected, rows_flagged)
        VALUES (p_file, p_staged, p_loaded, p_rejected, p_flagged);
    END log_load;

    PROCEDURE load_reference IS
        v_staged NUMBER;
        v_loaded NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_staged FROM stg_circuits;
        INSERT INTO circuits (circuit_id, circuit_ref, name, location, country, lat, lng, alt, url)
        SELECT TO_NUMBER(circuit_id), cln(circuit_ref), SUBSTR(cln(name), 1, 120),
               SUBSTR(cln(location), 1, 100), SUBSTR(cln(country), 1, 60),
               TO_NUMBER(cln(lat)), TO_NUMBER(cln(lng)),
               CASE WHEN cln(alt) = '0' THEN NULL ELSE TO_NUMBER(cln(alt)) END,
               SUBSTR(cln(url), 1, 300)
        FROM stg_circuits;
        v_loaded := SQL%ROWCOUNT;
        log_load('circuits.csv', v_staged, v_loaded, v_staged - v_loaded, 0);

        SELECT COUNT(*) INTO v_staged FROM stg_constructors;
        INSERT INTO constructors (constructor_id, constructor_ref, name, nationality, url)
        SELECT TO_NUMBER(constructor_id), cln(constructor_ref), SUBSTR(cln(name), 1, 100),
               SUBSTR(cln(nationality), 1, 50), SUBSTR(cln(url), 1, 300)
        FROM stg_constructors;
        v_loaded := SQL%ROWCOUNT;
        log_load('constructors.csv', v_staged, v_loaded, v_staged - v_loaded, 0);

        SELECT COUNT(*) INTO v_staged FROM stg_drivers;
        INSERT INTO drivers (driver_id, driver_ref, driver_number, code, forename, surname, dob, nationality, url)
        SELECT TO_NUMBER(driver_id), cln(driver_ref), TO_NUMBER(cln(driver_number)),
               SUBSTR(cln(code), 1, 3), SUBSTR(cln(forename), 1, 60), SUBSTR(cln(surname), 1, 60),
               TO_DATE(cln(dob), 'YYYY-MM-DD'), SUBSTR(cln(nationality), 1, 50), SUBSTR(cln(url), 1, 300)
        FROM stg_drivers;
        v_loaded := SQL%ROWCOUNT;
        log_load('drivers.csv', v_staged, v_loaded, v_staged - v_loaded, 0);

        SELECT COUNT(*) INTO v_staged FROM stg_seasons;
        INSERT INTO seasons (season_year, url)
        SELECT TO_NUMBER(season_year), SUBSTR(cln(url), 1, 300)
        FROM stg_seasons;
        v_loaded := SQL%ROWCOUNT;
        log_load('seasons.csv', v_staged, v_loaded, v_staged - v_loaded, 0);

        SELECT COUNT(*) INTO v_staged FROM stg_status;
        INSERT INTO status_codes (status_id, status, status_category)
        SELECT TO_NUMBER(status_id), SUBSTR(cln(status), 1, 60),
               CASE
                   WHEN TO_NUMBER(status_id) = 1 THEN 'FINISHED'
                   WHEN cln(status) LIKE '+%' OR TO_NUMBER(status_id) = 135 THEN 'LAPPED'
                   WHEN TO_NUMBER(status_id) IN (3, 4, 100, 125) THEN 'COLLISION'
                   WHEN TO_NUMBER(status_id) IN (5, 120, 124, 127) THEN 'ENGINE'
                   WHEN TO_NUMBER(status_id) = 6 THEN 'GEARBOX'
                   WHEN TO_NUMBER(status_id) IN (23, 128) THEN 'BRAKES'
                   WHEN TO_NUMBER(status_id) = 22 THEN 'SUSPENSION'
                   WHEN TO_NUMBER(status_id) IN (7, 8, 9, 10, 21, 24, 25, 26, 30, 32, 34, 36, 37, 38, 39,
                                                 40, 42, 43, 44, 46, 47, 48, 49, 51, 58, 59, 63, 64, 66,
                                                 67, 68, 69, 70, 71, 73, 76, 78, 83, 84, 85, 86, 87, 90,
                                                 91, 97, 99, 103, 104, 106, 113, 114, 115, 117, 118, 119,
                                                 126, 133, 134) THEN 'OTHER_MECHANICAL'
                   ELSE 'OTHER'
               END
        FROM stg_status;
        v_loaded := SQL%ROWCOUNT;
        log_load('status.csv', v_staged, v_loaded, v_staged - v_loaded, 0);

        SELECT COUNT(*) INTO v_staged FROM stg_races;
        INSERT INTO races (race_id, season_year, round_no, circuit_id, race_name, race_date, race_time, url)
        SELECT TO_NUMBER(race_id), TO_NUMBER(season_year), TO_NUMBER(round_no), TO_NUMBER(circuit_id),
               SUBSTR(cln(race_name), 1, 100), TO_DATE(cln(race_date), 'YYYY-MM-DD'),
               SUBSTR(cln(race_time), 1, 10), SUBSTR(cln(url), 1, 300)
        FROM stg_races;
        v_loaded := SQL%ROWCOUNT;
        log_load('races.csv', v_staged, v_loaded, v_staged - v_loaded, 0);
    END load_reference;

    PROCEDURE load_results IS
        TYPE t_tab IS TABLE OF race_results%ROWTYPE;
        v_tab      t_tab;
        v_staged   NUMBER;
        v_loaded   NUMBER := 0;
        v_rejected NUMBER;
        v_flagged  NUMBER;
        CURSOR c_res IS
            SELECT TO_NUMBER(s.result_id), TO_NUMBER(s.race_id), TO_NUMBER(s.driver_id),
                   TO_NUMBER(s.constructor_id), TO_NUMBER(cln(s.car_number)), TO_NUMBER(cln(s.grid)),
                   TO_NUMBER(cln(s.finish_position)), SUBSTR(cln(s.position_text), 1, 5),
                   TO_NUMBER(s.position_order), TO_NUMBER(cln(s.points)),
                   TO_NUMBER(cln(s.laps_completed)), SUBSTR(cln(s.result_time), 1, 20),
                   TO_NUMBER(cln(s.milliseconds)), TO_NUMBER(cln(s.fastest_lap)),
                   TO_NUMBER(cln(s.fastest_lap_rank)), SUBSTR(cln(s.fastest_lap_time), 1, 15),
                   TO_NUMBER(cln(s.fastest_lap_speed)), TO_NUMBER(s.status_id),
                   CASE WHEN t.n > 2 THEN 'Y' ELSE 'N' END
            FROM stg_results s
            JOIN races r ON r.race_id = TO_NUMBER(s.race_id)
            JOIN drivers d ON d.driver_id = TO_NUMBER(s.driver_id)
            JOIN constructors c ON c.constructor_id = TO_NUMBER(s.constructor_id)
            JOIN status_codes st ON st.status_id = TO_NUMBER(s.status_id)
            JOIN (SELECT race_id, constructor_id, COUNT(DISTINCT driver_id) AS n
                  FROM stg_results GROUP BY race_id, constructor_id) t
              ON t.race_id = s.race_id AND t.constructor_id = s.constructor_id
            ORDER BY TO_NUMBER(s.result_id);
    BEGIN
        SELECT COUNT(*) INTO v_staged FROM stg_results;
        OPEN c_res;
        LOOP
            FETCH c_res BULK COLLECT INTO v_tab LIMIT 5000;
            EXIT WHEN v_tab.COUNT = 0;
            FORALL i IN 1 .. v_tab.COUNT
                INSERT INTO race_results VALUES v_tab(i);
            v_loaded := v_loaded + v_tab.COUNT;
        END LOOP;
        CLOSE c_res;

        INSERT INTO rejected_rows (source_file, source_key, raw_data, reject_reason)
        SELECT 'results.csv', s.result_id,
               SUBSTR(s.result_id || ',' || s.race_id || ',' || s.driver_id || ',' ||
                      s.constructor_id || ',' || s.status_id, 1, 4000),
               'Missing parent record (race, driver, constructor or status)'
        FROM stg_results s
        WHERE NOT EXISTS (SELECT 1 FROM races r WHERE r.race_id = TO_NUMBER(s.race_id))
           OR NOT EXISTS (SELECT 1 FROM drivers d WHERE d.driver_id = TO_NUMBER(s.driver_id))
           OR NOT EXISTS (SELECT 1 FROM constructors c WHERE c.constructor_id = TO_NUMBER(s.constructor_id))
           OR NOT EXISTS (SELECT 1 FROM status_codes st WHERE st.status_id = TO_NUMBER(s.status_id));
        v_rejected := SQL%ROWCOUNT;

        SELECT COUNT(*) INTO v_flagged FROM race_results WHERE team_limit_flag = 'Y';
        log_load('results.csv', v_staged, v_loaded, v_rejected, v_flagged);
    END load_results;

    PROCEDURE load_pit_stops IS
        TYPE t_tab IS TABLE OF pit_stops%ROWTYPE;
        v_tab      t_tab;
        v_staged   NUMBER;
        v_loaded   NUMBER := 0;
        v_rejected NUMBER;
        CURSOR c_pit IS
            SELECT TO_NUMBER(p.race_id), TO_NUMBER(p.driver_id), TO_NUMBER(p.stop_no),
                   TO_NUMBER(p.lap), SUBSTR(cln(p.stop_time), 1, 10),
                   SUBSTR(cln(p.duration_txt), 1, 15), TO_NUMBER(cln(p.duration_ms))
            FROM stg_pit_stops p
            WHERE EXISTS (SELECT 1 FROM race_results rr
                          WHERE rr.race_id = TO_NUMBER(p.race_id)
                            AND rr.driver_id = TO_NUMBER(p.driver_id)
                            AND TO_NUMBER(p.lap) BETWEEN 1 AND rr.laps_completed)
            ORDER BY TO_NUMBER(p.race_id), TO_NUMBER(p.driver_id), TO_NUMBER(p.stop_no);
    BEGIN
        SELECT COUNT(*) INTO v_staged FROM stg_pit_stops;
        OPEN c_pit;
        LOOP
            FETCH c_pit BULK COLLECT INTO v_tab LIMIT 5000;
            EXIT WHEN v_tab.COUNT = 0;
            FORALL i IN 1 .. v_tab.COUNT
                INSERT INTO pit_stops VALUES v_tab(i);
            v_loaded := v_loaded + v_tab.COUNT;
        END LOOP;
        CLOSE c_pit;

        INSERT INTO rejected_rows (source_file, source_key, raw_data, reject_reason)
        SELECT 'pit_stops.csv', p.race_id || '-' || p.driver_id || '-' || p.stop_no,
               SUBSTR(p.race_id || ',' || p.driver_id || ',' || p.stop_no || ',' || p.lap || ',' ||
                      p.stop_time || ',' || p.duration_txt || ',' || p.duration_ms, 1, 4000),
               'Rule iv violated: pit stop lap ' || p.lap || ' is below 1 or above the laps completed by the driver'
        FROM stg_pit_stops p
        WHERE NOT EXISTS (SELECT 1 FROM race_results rr
                          WHERE rr.race_id = TO_NUMBER(p.race_id)
                            AND rr.driver_id = TO_NUMBER(p.driver_id)
                            AND TO_NUMBER(p.lap) BETWEEN 1 AND rr.laps_completed);
        v_rejected := SQL%ROWCOUNT;
        log_load('pit_stops.csv', v_staged, v_loaded, v_rejected, 0);
    END load_pit_stops;

    PROCEDURE run_all IS
    BEGIN
        DELETE FROM pit_stops;
        DELETE FROM race_results;
        DELETE FROM races;
        DELETE FROM seasons;
        DELETE FROM status_codes;
        DELETE FROM drivers;
        DELETE FROM constructors;
        DELETE FROM circuits;
        DELETE FROM rejected_rows;
        DELETE FROM load_log;
        load_reference;
        load_results;
        load_pit_stops;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20001, 'Data load failed: ' || SQLERRM);
    END run_all;

END pkg_data_load;
/
