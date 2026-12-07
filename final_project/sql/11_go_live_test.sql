-- ===========================================
-- SCRIPT  : 11_go_live_test.sql
-- Phase   : 5 - prove every rule (R1 to R6) and every trigger (T1 to T6, H1 to H4)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- Re-runnable: every rental is returned and every test change is restored.
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_start   TIMESTAMP := SYSTIMESTAMP;
    v_a       stations%ROWTYPE;     -- normal station, crosses its low-stock limit
    v_e       stations%ROWTYPE;     -- small station, emptied for R4
    v_c       stations%ROWTYPE;     -- station made full for R4
    v_rental  rentals.rental_id%TYPE;
    v_r       rentals%ROWTYPE;
    v_bike    bikes%ROWTYPE;
    v_count   PLS_INTEGER;
    v_old_cap stations.capacity%TYPE;
    v_riders  SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST('rider_jean', 'rider_grace', 'rider_paul');

    PROCEDURE result(p_test IN VARCHAR2, p_ok IN BOOLEAN, p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_test || CASE WHEN p_ok THEN ' PASS: ' ELSE ' FAIL: ' END || p_msg);
    END result;

    PROCEDURE expect(p_test IN VARCHAR2, p_expected IN PLS_INTEGER,
                     p_code IN PLS_INTEGER, p_errm IN VARCHAR2) IS
    BEGIN
        result(p_test, p_code = p_expected, p_errm);
    END expect;

    FUNCTION docked(p_id IN VARCHAR2) RETURN NUMBER IS
        v_n stations.docked_bikes%TYPE;
    BEGIN
        SELECT docked_bikes INTO v_n FROM stations WHERE station_id = p_id;
        RETURN v_n;
    END docked;

    FUNCTION open_alerts(p_id IN VARCHAR2, p_type IN VARCHAR2) RETURN NUMBER IS
        v_n PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO v_n
        FROM   station_alerts
        WHERE  station_id = p_id AND alert_type = p_type AND is_resolved = 'N';
        RETURN v_n;
    END open_alerts;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========== BIKEFLOW GO-LIVE TEST ==========');

    -- ---------- G0: setup ----------
    SELECT COUNT(*) INTO v_count FROM app_users WHERE username = 'rider_test';
    IF v_count = 0 THEN
        pkg_bikeflow.add_account('mgr_nicolas', 'rider_test', 'Test Rider', 'test@bikeflow.test', 'RIDER');
        DBMS_OUTPUT.PUT_LINE('G0: manager created account rider_test (ADD_ACCOUNT)');
    ELSE
        pkg_bikeflow.set_account_status('mgr_nicolas', 'rider_test', 'Y');
    END IF;

    -- A: 5+ bikes, all available, free docks; its limit is put 1 below its bikes
    SELECT * INTO v_a
    FROM   stations s
    WHERE  s.is_active = 'Y'
    AND    s.docked_bikes >= 5
    AND    s.docked_bikes < s.capacity
    AND    NOT EXISTS (SELECT 1 FROM bikes b
                       WHERE b.station_id = s.station_id AND b.status <> 'AVAILABLE')
    ORDER  BY s.station_id
    FETCH FIRST 1 ROW ONLY;

    UPDATE stations SET low_stock_limit = docked_bikes - 1 WHERE station_id = v_a.station_id;
    COMMIT;
    SELECT * INTO v_a FROM stations WHERE station_id = v_a.station_id;

    -- E: 1 to 3 bikes, all available
    SELECT * INTO v_e
    FROM   stations s
    WHERE  s.is_active = 'Y'
    AND    s.docked_bikes BETWEEN 1 AND 3
    AND    s.station_id <> v_a.station_id
    AND    NOT EXISTS (SELECT 1 FROM bikes b
                       WHERE b.station_id = s.station_id AND b.status <> 'AVAILABLE')
    ORDER  BY s.docked_bikes, s.station_id
    FETCH FIRST 1 ROW ONLY;

    -- C: at least 1 bike and 2 free docks
    SELECT * INTO v_c
    FROM   stations s
    WHERE  s.is_active = 'Y'
    AND    s.docked_bikes >= 1
    AND    s.docked_bikes < s.capacity - 1
    AND    s.station_id NOT IN (v_a.station_id, v_e.station_id)
    ORDER  BY s.station_id
    FETCH FIRST 1 ROW ONLY;

    DBMS_OUTPUT.PUT_LINE('Station A: ' || v_a.station_name || ' (' || v_a.docked_bikes || '/' ||
                         v_a.capacity || ', low limit ' || v_a.low_stock_limit || ')');
    DBMS_OUTPUT.PUT_LINE('Station E: ' || v_e.station_name || ' (' || v_e.docked_bikes || '/' || v_e.capacity || ')');
    DBMS_OUTPUT.PUT_LINE('Station C: ' || v_c.station_name || ' (' || v_c.docked_bikes || '/' || v_c.capacity || ')');
    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');

    -- ---------- G1: rent works, T2 and T3 fire ----------
    BEGIN
        pkg_bikeflow.rent_bike('rider_jean', v_a.station_id, NULL, v_rental);
        SELECT * INTO v_r    FROM rentals WHERE rental_id = v_rental;
        SELECT * INTO v_bike FROM bikes   WHERE bike_id   = v_r.bike_id;
        result('G1 ', v_bike.status = 'IN_USE' AND docked(v_a.station_id) = v_a.docked_bikes - 1,
               'rental ' || v_rental || ', bike ' || v_bike.bike_code || ' is ' || v_bike.status ||
               ', station A ' || v_a.docked_bikes || ' -> ' || docked(v_a.station_id) || ' (T2)');
        result('G1b', open_alerts(v_a.station_id, 'LOW_STOCK') > 0,
               'LOW_STOCK alert opened for station A (T3)');
    EXCEPTION
        WHEN OTHERS THEN result('G1 ', FALSE, SQLERRM);
    END;

    -- ---------- G2: R3 one active rental per rider ----------
    BEGIN
        pkg_bikeflow.rent_bike('rider_jean', v_a.station_id, NULL, v_rental);
        result('G2 ', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G2 ', pkg_errors.c_err_active_rental, SQLCODE, SQLERRM);
    END;

    -- ---------- G3: R5 a ride must end after it starts ----------
    BEGIN
        pkg_bikeflow.return_bike('rider_jean', v_a.station_id, SYSTIMESTAMP - INTERVAL '1' DAY, v_rental);
        result('G3 ', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G3 ', pkg_errors.c_err_bad_ride_time, SQLCODE, SQLERRM);
    END;

    -- ---------- G4: return works, T1 T2 T3 fire ----------
    BEGIN
        pkg_bikeflow.return_bike('rider_jean', v_a.station_id, NULL, v_rental);
        SELECT * INTO v_r    FROM rentals WHERE rental_id = v_rental;
        SELECT * INTO v_bike FROM bikes   WHERE bike_id   = v_r.bike_id;
        result('G4 ', v_r.status = 'COMPLETED' AND v_r.duration_min IS NOT NULL,
               'rental ' || v_rental || ' COMPLETED, duration ' || v_r.duration_min || ' min (T1)');
        result('G4b', v_bike.status = 'AVAILABLE' AND v_bike.station_id = v_a.station_id
                      AND docked(v_a.station_id) = v_a.docked_bikes,
               'bike ' || v_bike.bike_code || ' AVAILABLE at A, station A back to ' ||
               docked(v_a.station_id) || ' (T2)');
        result('G4c', open_alerts(v_a.station_id, 'LOW_STOCK') = 0,
               'LOW_STOCK alert resolved for station A (T3)');
    EXCEPTION
        WHEN OTHERS THEN result('G4 ', FALSE, SQLERRM);
    END;

    -- ---------- G5: R1 inactive account ----------
    BEGIN
        pkg_bikeflow.rent_bike('rider_old', v_a.station_id, NULL, v_rental);
        result('G5 ', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G5 ', pkg_errors.c_err_user_inactive, SQLCODE, SQLERRM);
    END;

    -- ---------- G6: R6 only a manager changes capacity ----------
    BEGIN
        pkg_bikeflow.change_capacity('rider_grace', v_a.station_id, 50);
        result('G6 ', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G6 ', pkg_errors.c_err_not_allowed, SQLCODE, SQLERRM);
    END;

    -- ---------- G7: technician marks a bike BROKEN, T5 fires ----------
    SELECT * INTO v_bike
    FROM   bikes
    WHERE  station_id = v_a.station_id AND status = 'AVAILABLE'
    ORDER  BY bike_id
    FETCH FIRST 1 ROW ONLY;

    BEGIN
        pkg_bikeflow.mark_broken('tech_aline', v_bike.bike_code, 'Flat tyre (go-live test)');
        SELECT * INTO v_bike FROM bikes WHERE bike_id = v_bike.bike_id;
        result('G7 ', v_bike.status = 'BROKEN',
               'bike ' || v_bike.bike_code || ' is now ' || v_bike.status || ' (T5)');
    EXCEPTION
        WHEN OTHERS THEN result('G7 ', FALSE, SQLERRM);
    END;

    -- ---------- G8: R2 package refuses a broken bike ----------
    BEGIN
        pkg_bikeflow.rent_bike('rider_grace', v_a.station_id, v_bike.bike_code, v_rental);
        result('G8 ', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G8 ', pkg_errors.c_err_bike_broken, SQLCODE, SQLERRM);
    END;

    -- ---------- G9: R2 trigger T4 blocks a direct SQL update ----------
    BEGIN
        UPDATE bikes SET status = 'IN_USE', station_id = NULL WHERE bike_id = v_bike.bike_id;
        result('G9 ', FALSE, 'no error raised');
        ROLLBACK;
    EXCEPTION
        WHEN OTHERS THEN expect('G9 ', pkg_errors.c_err_bike_broken, SQLCODE, SQLERRM);
    END;

    -- ---------- G10: technician repairs the bike ----------
    BEGIN
        pkg_bikeflow.mark_repaired('tech_aline', v_bike.bike_code, 'Tyre replaced (go-live test)');
        SELECT * INTO v_bike FROM bikes WHERE bike_id = v_bike.bike_id;
        result('G10', v_bike.status = 'AVAILABLE',
               'bike ' || v_bike.bike_code || ' is ' || v_bike.status || ' again (T5)');
    EXCEPTION
        WHEN OTHERS THEN result('G10', FALSE, SQLERRM);
    END;

    -- ---------- G11: R4 cannot rent from an empty station ----------
    BEGIN
        FOR i IN 1 .. v_e.docked_bikes LOOP
            pkg_bikeflow.rent_bike(v_riders(i), v_e.station_id, NULL, v_rental);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('     station E emptied: ' || docked(v_e.station_id) || ' bikes left');
        pkg_bikeflow.rent_bike('rider_test', v_e.station_id, NULL, v_rental);
        result('G11', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G11', pkg_errors.c_err_station_empty, SQLCODE, SQLERRM);
    END;

    -- give the bikes back to E
    FOR i IN 1 .. v_e.docked_bikes LOOP
        pkg_bikeflow.return_bike(v_riders(i), v_e.station_id, NULL, v_rental);
    END LOOP;

    -- ---------- G12: R4 cannot return to a full station ----------
    v_old_cap := v_c.capacity;
    BEGIN
        pkg_bikeflow.change_capacity('mgr_nicolas', v_c.station_id, v_c.docked_bikes);   -- C is now full
        pkg_bikeflow.rent_bike('rider_grace', v_a.station_id, NULL, v_rental);
        pkg_bikeflow.return_bike('rider_grace', v_c.station_id, NULL, v_rental);
        result('G12', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G12', pkg_errors.c_err_station_full, SQLCODE, SQLERRM);
    END;
    pkg_bikeflow.return_bike('rider_grace', v_a.station_id, NULL, v_rental);

    -- ---------- G13: R4 capacity cannot go below the bikes docked ----------
    BEGIN
        pkg_bikeflow.change_capacity('mgr_nicolas', v_c.station_id, v_c.docked_bikes - 1);
        result('G13', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G13', pkg_errors.c_err_invalid_value, SQLCODE, SQLERRM);
    END;
    pkg_bikeflow.change_capacity('mgr_nicolas', v_c.station_id, v_old_cap);            -- restore

    -- ---------- G14: deactivated account, and a manager cannot deactivate self ----------
    BEGIN
        pkg_bikeflow.set_account_status('mgr_nicolas', 'rider_test', 'N');
        pkg_bikeflow.rent_bike('rider_test', v_a.station_id, NULL, v_rental);
        result('G14', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G14', pkg_errors.c_err_user_inactive, SQLCODE, SQLERRM);
    END;

    BEGIN
        pkg_bikeflow.set_account_status('mgr_nicolas', 'mgr_nicolas', 'N');
        result('G14b', FALSE, 'no error raised');
    EXCEPTION
        WHEN OTHERS THEN expect('G14b', pkg_errors.c_err_invalid_value, SQLCODE, SQLERRM);
    END;
    pkg_bikeflow.set_account_status('mgr_nicolas', 'rider_test', 'Y');                 -- restore

    -- ---------- G15: compound trigger T6 blocks over-filling by direct SQL ----------
    BEGIN
        UPDATE bikes
        SET    station_id = v_c.station_id
        WHERE  bike_id IN (SELECT bike_id FROM bikes
                           WHERE  status = 'AVAILABLE' AND station_id <> v_c.station_id
                           AND    ROWNUM <= 60);
        result('G15', FALSE, 'no error raised');
        ROLLBACK;
    EXCEPTION
        WHEN OTHERS THEN expect('G15', pkg_errors.c_err_station_full, SQLCODE, SQLERRM);
    END;

    -- ---------- restore station A ----------
    UPDATE stations SET low_stock_limit = 3 WHERE station_id = v_a.station_id;
    COMMIT;

    -- ---------- G16: history ----------
    SELECT COUNT(*) INTO v_count FROM audit_log WHERE changed_at >= v_start;
    result('G16', v_count > 0, v_count || ' audit rows written during this test (H1 to H4 + DENIED)');

    DBMS_OUTPUT.PUT_LINE('===========================================');
END;
/

-- evidence for the report
SELECT table_name, action, COUNT(*) AS rows_logged
FROM   audit_log
WHERE  changed_at >= SYSTIMESTAMP - INTERVAL '10' MINUTE
GROUP  BY table_name, action
ORDER  BY table_name, action;

SELECT alert_id, station_id, alert_type, is_resolved, message
FROM   station_alerts
ORDER  BY alert_id DESC
FETCH FIRST 5 ROWS ONLY;

SELECT r.rental_id, u.username, r.start_station_id, r.end_station_id,
       r.duration_min, r.status
FROM   rentals r
JOIN   app_users u ON u.user_id = r.user_id
ORDER  BY r.rental_id;