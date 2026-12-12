-- 08_pkg_strike.sql  (run in the wildlife connection, with F5)
-- The actions on strikes, one procedure per action. Each one checks access first (rule 1).
--
-- Error numbers used here (business rules):
--   -20010 strike does not exist          -20015 height out of range (rule 3)
--   -20011 date missing or in the future   -20016 speed out of range (rule 3)
--   -20012 airport not valid (rule 2)      -20017 damage code not valid
--   -20013 aircraft not valid (rule 2)     -20020 officer not at this airport
--   -20014 species not valid (rule 2)      -20021 strike already closed
--                                          -20022 strike not reviewed yet (rule 4)

-- New strikes typed by users get ids above the highest FAA number (1,964,856)
CREATE SEQUENCE strikes_seq START WITH 2000000;

CREATE OR REPLACE PACKAGE pkg_strike AS
    -- Reporter
    PROCEDURE submit_strike(
        p_user_id      IN  NUMBER,
        p_strike_date  IN  DATE,
        p_airport_id   IN  VARCHAR2,
        p_aircraft     IN  VARCHAR2,
        p_species_id   IN  VARCHAR2,
        p_phase        IN  VARCHAR2 DEFAULT NULL,
        p_height_ft    IN  NUMBER   DEFAULT NULL,
        p_speed_kts    IN  NUMBER   DEFAULT NULL,
        p_damage_code  IN  VARCHAR2 DEFAULT 'N',
        p_strike_id    OUT NUMBER);

    PROCEDURE view_my_strikes(p_user_id IN NUMBER);

    -- Wildlife Officer
    PROCEDURE review_strike(p_user_id IN NUMBER, p_strike_id IN NUMBER, p_note IN VARCHAR2);

    -- Safety Analyst
    PROCEDURE close_strike(p_user_id IN NUMBER, p_strike_id IN NUMBER);
END pkg_strike;
/

CREATE OR REPLACE PACKAGE BODY pkg_strike AS

    -- Returns the strike's row, or stops with -20010 if it does not exist
    FUNCTION get_strike(p_strike_id IN NUMBER) RETURN strikes%ROWTYPE IS
        r strikes%ROWTYPE;
    BEGIN
        SELECT * INTO r FROM strikes WHERE strike_id = p_strike_id;
        RETURN r;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20010, 'Strike ' || p_strike_id || ' does not exist.');
    END get_strike;

    ------------------------------------------------------------------
    PROCEDURE submit_strike(
        p_user_id      IN  NUMBER,
        p_strike_date  IN  DATE,
        p_airport_id   IN  VARCHAR2,
        p_aircraft     IN  VARCHAR2,
        p_species_id   IN  VARCHAR2,
        p_phase        IN  VARCHAR2 DEFAULT NULL,
        p_height_ft    IN  NUMBER   DEFAULT NULL,
        p_speed_kts    IN  NUMBER   DEFAULT NULL,
        p_damage_code  IN  VARCHAR2 DEFAULT 'N',
        p_strike_id    OUT NUMBER)
    IS
        l_aircraft_id  aircraft_types.aircraft_type_id%TYPE;
        l_phase_id     flight_phases.phase_id%TYPE;
        l_count        NUMBER;
        l_status       strikes.status%TYPE;
    BEGIN
        pkg_security.check_access(p_user_id, 'SUBMIT_STRIKE');            -- rule 1

        -- Rule 2: date, airport, aircraft and species must be valid
        IF p_strike_date IS NULL OR p_strike_date > SYSDATE THEN
            RAISE_APPLICATION_ERROR(-20011, 'Strike date must be given and cannot be in the future (rule 2).');
        END IF;

        SELECT COUNT(*) INTO l_count FROM airports WHERE airport_id = UPPER(p_airport_id);
        IF l_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20012, 'Airport ' || p_airport_id || ' is not a known airport (rule 2).');
        END IF;

        BEGIN
            SELECT aircraft_type_id INTO l_aircraft_id
            FROM   aircraft_types WHERE aircraft_name = UPPER(p_aircraft);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20013, 'Aircraft ' || p_aircraft || ' is not a known aircraft type (rule 2).');
        END;

        SELECT COUNT(*) INTO l_count FROM species WHERE species_id = UPPER(p_species_id);
        IF l_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20014, 'Species ' || p_species_id || ' is not a known species code (rule 2).');
        END IF;

        -- Rule 3: height and speed in range (limits from pkg_rules)
        IF p_height_ft IS NOT NULL AND (p_height_ft < 0 OR p_height_ft > pkg_rules.c_max_height_ft) THEN
            RAISE_APPLICATION_ERROR(-20015, 'Height ' || p_height_ft || ' ft must be between 0 and '
                                            || pkg_rules.c_max_height_ft || ' (rule 3).');
        END IF;
        IF p_speed_kts IS NOT NULL AND (p_speed_kts < 0 OR p_speed_kts > pkg_rules.c_max_speed_kts) THEN
            RAISE_APPLICATION_ERROR(-20016, 'Speed ' || p_speed_kts || ' kts must be between 0 and '
                                            || pkg_rules.c_max_speed_kts || ' (rule 3).');
        END IF;

        SELECT COUNT(*) INTO l_count FROM damage_levels WHERE damage_code = UPPER(p_damage_code);
        IF l_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20017, 'Damage code ' || p_damage_code || ' must be N, M, M?, S or D.');
        END IF;

        -- Optional flight phase: look up its id if given
        IF p_phase IS NOT NULL THEN
            BEGIN
                SELECT phase_id INTO l_phase_id FROM flight_phases WHERE UPPER(phase_name) = UPPER(p_phase);
            EXCEPTION
                WHEN NO_DATA_FOUND THEN l_phase_id := NULL;
            END;
        END IF;

        p_strike_id := strikes_seq.NEXTVAL;

        INSERT INTO strikes (strike_id, strike_date, airport_id, aircraft_type_id, species_id,
                             phase_id, height_ft, speed_kts, damage_code, reported_by, source)
        VALUES (p_strike_id, p_strike_date, UPPER(p_airport_id), l_aircraft_id, UPPER(p_species_id),
                l_phase_id, p_height_ft, p_speed_kts, UPPER(p_damage_code), p_user_id, 'Online report');

        SELECT status INTO l_status FROM strikes WHERE strike_id = p_strike_id;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Strike ' || p_strike_id || ' saved. Status: ' || l_status || '.');
    END submit_strike;

    ------------------------------------------------------------------
    PROCEDURE view_my_strikes(p_user_id IN NUMBER) IS
        CURSOR c_mine IS
            SELECT s.strike_id, s.strike_date, s.airport_id, p.species_name, s.damage_code, s.status
            FROM   strikes s
            JOIN   species p ON p.species_id = s.species_id
            WHERE  s.reported_by = p_user_id
            ORDER  BY s.strike_id DESC;
        l_found BOOLEAN := FALSE;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_OWN_STRIKES');          -- rule 1

        DBMS_OUTPUT.PUT_LINE(RPAD('STRIKE', 10) || RPAD('DATE', 13) || RPAD('AIRPORT', 9)
                             || RPAD('SPECIES', 26) || RPAD('DMG', 5) || 'STATUS');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 80, '-'));
        FOR r IN c_mine LOOP
            l_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.strike_id, 10) || RPAD(TO_CHAR(r.strike_date, 'DD-MON-YYYY'), 13)
                                 || RPAD(r.airport_id, 9) || RPAD(SUBSTR(r.species_name, 1, 24), 26)
                                 || RPAD(NVL(r.damage_code, '-'), 5) || r.status);
        END LOOP;
        IF NOT l_found THEN
            DBMS_OUTPUT.PUT_LINE('You have not submitted any strikes yet.');
        END IF;
    END view_my_strikes;

    ------------------------------------------------------------------
    PROCEDURE review_strike(p_user_id IN NUMBER, p_strike_id IN NUMBER, p_note IN VARCHAR2) IS
        r          strikes%ROWTYPE;
        l_airport  app_users.home_airport_id%TYPE;
    BEGIN
        pkg_security.check_access(p_user_id, 'REVIEW_STRIKE');            -- rule 1
        r := get_strike(p_strike_id);

        -- An officer reviews only strikes at their own airport
        SELECT home_airport_id INTO l_airport FROM app_users WHERE user_id = p_user_id;
        IF l_airport IS NULL OR l_airport <> r.airport_id THEN
            RAISE_APPLICATION_ERROR(-20020, 'You can only review strikes at your airport ('
                                            || NVL(l_airport, 'none') || '). This strike is at ' || r.airport_id || '.');
        END IF;

        IF r.status = 'CLOSED' THEN
            RAISE_APPLICATION_ERROR(-20021, 'Strike ' || p_strike_id || ' is already closed.');
        END IF;

        -- Record what the officer did
        INSERT INTO officer_actions (strike_id, user_id, action_text)
        VALUES (p_strike_id, p_user_id, p_note);

        -- A damaging strike keeps waiting for the analyst (rule 4); others become REVIEWED
        IF r.status = 'PENDING_REVIEW' THEN
            UPDATE strikes SET status = 'REVIEWED' WHERE strike_id = p_strike_id;
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Strike ' || p_strike_id || ' reviewed. Note saved.');
    END review_strike;

    ------------------------------------------------------------------
    PROCEDURE close_strike(p_user_id IN NUMBER, p_strike_id IN NUMBER) IS
        r strikes%ROWTYPE;
    BEGIN
        pkg_security.check_access(p_user_id, 'CLOSE_STRIKE');             -- rule 1 (analysts only)
        r := get_strike(p_strike_id);

        IF r.status = 'CLOSED' THEN
            RAISE_APPLICATION_ERROR(-20021, 'Strike ' || p_strike_id || ' is already closed.');
        ELSIF r.status = 'PENDING_REVIEW' THEN
            RAISE_APPLICATION_ERROR(-20022, 'Strike ' || p_strike_id
                                            || ' must be reviewed by a wildlife officer before it is closed (rule 4).');
        END IF;

        UPDATE strikes SET status = 'CLOSED' WHERE strike_id = p_strike_id;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Strike ' || p_strike_id || ' closed by the safety analyst.');
    END close_strike;

END pkg_strike;
/

------------------------------------------------------------------
-- Tests: SET SERVEROUTPUT ON first, then run each block with Ctrl+Enter (remove the -- first)
------------------------------------------------------------------
-- A. Break rule 3 on purpose (height -500): ORA-20015
-- DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Approach', -500, NULL, 'N', l_id); END;
-- /
-- B. Break rule 2 on purpose (future date): ORA-20011
-- DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE + 5, 'KDEN', 'B-737-300', 'UNKBM', 'Approach', 500, NULL, 'N', l_id); END;
-- /
-- C. A correct report: "Strike 2000000 saved. Status: PENDING_REVIEW."
-- DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Approach', 500, 140, 'N', l_id); END;
-- /
-- D. The reporter sees their strikes
-- EXEC pkg_strike.view_my_strikes(2);
-- E. The analyst tries to close before review: ORA-20022 (rule 4)
-- EXEC pkg_strike.close_strike(4, 2000000);
-- F. The officer at KDEN reviews it
-- EXEC pkg_strike.review_strike(3, 2000000, 'Runway checked, bird remains removed.');
-- G. The reporter tries to close it: ORA-20002 (rule 1)
-- EXEC pkg_strike.close_strike(2, 2000000);
-- H. The analyst closes it
-- EXEC pkg_strike.close_strike(4, 2000000);






SET SERVEROUTPUT ON;
-- A. Rule 3 broken on purpose: ORA-20015
DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Approach', -500, NULL, 'N', l_id); END;
/
-- B. Rule 2 broken on purpose, a future date: ORA-20011
DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE + 5, 'KDEN', 'B-737-300', 'UNKBM', 'Approach', 500, NULL, 'N', l_id); END;
/
-- C. A correct report, saved as strike 2000000
DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Approach', 500, 140, 'N', l_id); END;
/
-- D. The reporter sees their strikes
EXEC pkg_strike.view_my_strikes(2);
-- E. The analyst tries to close before review: ORA-20022
EXEC pkg_strike.close_strike(4, 2000000);
-- F. The officer at KDEN reviews it
EXEC pkg_strike.review_strike(3, 2000000, 'Runway checked, bird remains removed.');
-- G. The reporter tries to close it: ORA-20002
EXEC pkg_strike.close_strike(2, 2000000);
-- H. The analyst closes it
EXEC pkg_strike.close_strike(4, 2000000);