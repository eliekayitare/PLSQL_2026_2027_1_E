SET SERVEROUTPUT ON
DECLARE
    v_race NUMBER; v_cons NUMBER; v_driver NUMBER;
    v_ferrari NUMBER; v_mclaren NUMBER;
    v_race2 NUMBER; v_cons2 NUMBER; v_driver2 NUMBER;
    v_pr NUMBER; v_pd NUMBER; v_laps NUMBER;
    PROCEDURE say (p_label IN VARCHAR2, p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 26) || p_msg);
    END say;
BEGIN
    SELECT race_id, constructor_id INTO v_race, v_cons FROM (
        SELECT rr.race_id, rr.constructor_id
        FROM race_results rr JOIN races r ON r.race_id = rr.race_id
        WHERE r.season_year >= 2020
        GROUP BY rr.race_id, rr.constructor_id
        HAVING COUNT(DISTINCT rr.driver_id) = 2
        ORDER BY rr.race_id DESC)
    WHERE ROWNUM = 1;

    SELECT driver_id INTO v_driver FROM drivers
    WHERE driver_id NOT IN (SELECT driver_id FROM race_results WHERE race_id = v_race)
      AND ROWNUM = 1;

    SELECT constructor_id INTO v_ferrari FROM constructors WHERE constructor_ref = 'ferrari';
    SELECT constructor_id INTO v_mclaren FROM constructors WHERE constructor_ref = 'mclaren';

    SELECT race_id, driver_id, laps_completed INTO v_pr, v_pd, v_laps FROM (
        SELECT race_id, driver_id, laps_completed FROM race_results
        WHERE laps_completed >= 10 ORDER BY result_id DESC)
    WHERE ROWNUM = 1;

    BEGIN
        SELECT race_id, constructor_id INTO v_race2, v_cons2 FROM (
            SELECT rr.race_id, rr.constructor_id
            FROM race_results rr JOIN races r ON r.race_id = rr.race_id
            WHERE r.season_year >= 2020
            GROUP BY rr.race_id, rr.constructor_id
            HAVING COUNT(DISTINCT rr.driver_id) = 1
            ORDER BY rr.race_id DESC)
        WHERE ROWNUM = 1;
        SELECT driver_id INTO v_driver2 FROM drivers
        WHERE driver_id NOT IN (SELECT driver_id FROM race_results WHERE race_id = v_race2)
          AND ROWNUM = 1;
        pkg_rules.add_race_result('fia_director', v_race2, v_driver2, v_cons2, 30, 40, 1);
        say('1 valid entry', 'ACCEPTED');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN say('1 valid entry', 'skipped: no team with 1 driver found');
        WHEN OTHERS THEN say('1 valid entry', SQLERRM);
    END;

    BEGIN
        pkg_rules.add_race_result('fia_director', v_race, v_driver, v_cons, 30, 40, 1);
        say('2 third driver', 'ACCEPTED (unexpected)');
    EXCEPTION WHEN OTHERS THEN say('2 third driver', SQLERRM);
    END;

    BEGIN
        pkg_rules.add_race_result('insp_anna', v_race, v_driver, v_cons, 30, 40, 1);
        say('3 inspector registers', 'ACCEPTED (unexpected)');
    EXCEPTION WHEN OTHERS THEN say('3 inspector registers', SQLERRM);
    END;

    BEGIN
        pkg_rules.add_race_result('team_ferrari', v_race, v_driver, v_mclaren, 30, 40, 1);
        say('4 Ferrari for McLaren', 'ACCEPTED (unexpected)');
    EXCEPTION WHEN OTHERS THEN say('4 Ferrari for McLaren', SQLERRM);
    END;

    BEGIN
        pkg_rules.add_pit_stop('team_ferrari', v_pr, v_pd, v_laps + 1);
        say('5 lap above laps', 'ACCEPTED (unexpected)');
    EXCEPTION WHEN OTHERS THEN say('5 lap above laps', SQLERRM);
    END;

    BEGIN
        pkg_rules.add_pit_stop('team_ferrari', v_pr, v_pd, 0);
        say('6 lap is 0', 'ACCEPTED (unexpected)');
    EXCEPTION WHEN OTHERS THEN say('6 lap is 0', SQLERRM);
    END;

    BEGIN
        pkg_rules.add_pit_stop('team_ferrari', v_pr, v_pd, 5);
        say('7 valid pit stop', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN say('7 valid pit stop', SQLERRM);
    END;

    ROLLBACK;
END;
/

SELECT (SELECT COUNT(*) FROM race_results) AS results_rows,
       (SELECT COUNT(*) FROM pit_stops) AS pit_rows
FROM dual;