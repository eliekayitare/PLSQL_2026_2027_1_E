-- 14_creative.sql  (run in the wildlife connection, with F5)
-- Creative extras:
--   1. SPECIES WATCHLIST: the admin marks dangerous species. A trigger raises an
--      alert as soon as a watched species is reported anywhere.
--   2. PRE-FLIGHT RISK BRIEFING: before a flight, an officer or analyst gets a
--      LOW / MEDIUM / HIGH risk score for one airport and one date, with advice.
--      It mixes history (month, damage, big animals) with the forecast from pkg_predict.
--
-- Error numbers used here:
--   -20060 airport not valid       -20061 species name not found

------------------------------------------------------------------
-- 1. SPECIES WATCHLIST (table 17)
------------------------------------------------------------------
CREATE TABLE species_watchlist (
    species_id  VARCHAR2(20)  CONSTRAINT pk_watchlist PRIMARY KEY
                              CONSTRAINT fk_watch_species REFERENCES species(species_id),
    reason      VARCHAR2(200) NOT NULL,
    added_by    VARCHAR2(30)  NOT NULL,
    added_on    DATE          DEFAULT SYSDATE NOT NULL
);

-- Start with the two species that cause the most damage (finding 3)
INSERT INTO species_watchlist (species_id, reason, added_by)
SELECT species_id, 'Very high damage rate in FAA history', 'admin_yousif'
FROM   species
WHERE  species_name IN ('White-tailed deer', 'Canada goose');
COMMIT;

-- TRIGGER 8: a watched species was reported -> alert straight away
CREATE OR REPLACE TRIGGER trg_watchlist_alert
AFTER INSERT ON strikes
FOR EACH ROW
DECLARE
    l_reason  species_watchlist.reason%TYPE;
    l_name    species.species_name%TYPE;
BEGIN
    IF pkg_ctl.g_bulk_load THEN          -- not during the big FAA load
        RETURN;
    END IF;

    SELECT w.reason, s.species_name INTO l_reason, l_name
    FROM   species_watchlist w JOIN species s ON s.species_id = w.species_id
    WHERE  w.species_id = :NEW.species_id;

    INSERT INTO risk_alerts (airport_id, alert_type, message)
    VALUES (:NEW.airport_id, 'WATCHLIST_SPECIES',
            'Watched species ' || l_name || ' hit an aircraft at ' || :NEW.airport_id
            || ' (strike ' || :NEW.strike_id || '). Reason on list: ' || l_reason);
EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL;         -- species is not on the watchlist: nothing to do
END;
/

------------------------------------------------------------------
-- 2. PRE-FLIGHT RISK BRIEFING
------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_briefing AS
    PROCEDURE preflight(p_user_id IN NUMBER, p_airport IN VARCHAR2, p_date IN DATE DEFAULT SYSDATE);
    PROCEDURE add_to_watchlist(p_user_id IN NUMBER, p_species_name IN VARCHAR2, p_reason IN VARCHAR2);
END pkg_briefing;
/

CREATE OR REPLACE PACKAGE BODY pkg_briefing AS

    PROCEDURE say(p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_text);
    END say;

    ------------------------------------------------------------------
    -- Score from 0 to 100, made of 4 parts:
    --   busy month    up to 30  (is this month busier than the airport's normal month?)
    --   damage        up to 30  (is the damage rate here higher than the national rate?)
    --   big animals   up to 30  (how many strikes this month were Large birds or animals?)
    --   risk flag     10        (airport already flagged HIGH_RISK by rule 6)
    --   70 or more = HIGH, 45 or more = MEDIUM, below 45 = LOW
    ------------------------------------------------------------------
    PROCEDURE preflight(p_user_id IN NUMBER, p_airport IN VARCHAR2, p_date IN DATE DEFAULT SYSDATE) IS
        l_airport     airports.airport_id%TYPE := UPPER(p_airport);
        l_name        airports.airport_name%TYPE;
        l_flag        airports.risk_flag%TYPE;
        l_month       NUMBER := EXTRACT(MONTH FROM p_date);
        l_all         NUMBER;   -- all strikes at this airport
        l_in_month    NUMBER;   -- strikes at this airport in this calendar month (all years)
        l_dmg_month   NUMBER;   -- damaging ones among them
        l_large       NUMBER;   -- Large animals among them
        l_nat_rate    NUMBER;   -- national damage rate in %
        l_busy_ratio  NUMBER;
        l_dmg_rate    NUMBER;
        l_large_pct   NUMBER;
        l_score       NUMBER := 0;
        l_level       VARCHAR2(10);
        l_forecast    NUMBER;
        l_time        VARCHAR2(20);
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_AIRPORT_RISK');   -- officers and analysts

        BEGIN
            SELECT airport_name, risk_flag INTO l_name, l_flag FROM airports WHERE airport_id = l_airport;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20060, 'Airport ' || p_airport || ' is not a known airport.');
        END;

        -- History of this airport in this calendar month
        SELECT COUNT(*),
               SUM(CASE WHEN strike_month = l_month THEN 1 ELSE 0 END),
               SUM(CASE WHEN strike_month = l_month THEN damaging_flag ELSE 0 END),
               SUM(CASE WHEN strike_month = l_month AND size_class = 'Large' THEN 1 ELSE 0 END)
        INTO   l_all, l_in_month, l_dmg_month, l_large
        FROM   v_strike_facts
        WHERE  airport_id = l_airport;

        SELECT ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) INTO l_nat_rate FROM v_strike_facts;

        say('==================================================');
        say(' PRE-FLIGHT RISK BRIEFING');
        say(' Airport : ' || l_airport || ' ' || l_name);
        say(' Date    : ' || TO_CHAR(p_date, 'DD Mon YYYY'));
        say('==================================================');

        IF NVL(l_in_month, 0) = 0 THEN
            say('No strikes on record here in ' || TO_CHAR(p_date, 'Month') || '. Risk: LOW.');
            RETURN;
        END IF;

        -- Part 1: busy month (1.0 = a normal month for this airport)
        l_busy_ratio := ROUND(l_in_month / (l_all / 12), 2);
        l_score := l_score + CASE WHEN l_busy_ratio >= 1.5 THEN 30 WHEN l_busy_ratio >= 1 THEN 20 ELSE 10 END;

        -- Part 2: damage rate this month here, against the national rate
        l_dmg_rate := ROUND(100 * l_dmg_month / l_in_month, 1);
        l_score := l_score + CASE WHEN l_dmg_rate >= 1.5 * l_nat_rate THEN 30
                                  WHEN l_dmg_rate >= l_nat_rate       THEN 20 ELSE 10 END;

        -- Part 3: share of Large birds / animals
        l_large_pct := ROUND(100 * l_large / l_in_month, 1);
        l_score := l_score + CASE WHEN l_large_pct >= 10 THEN 30 WHEN l_large_pct >= 5 THEN 20 ELSE 10 END;

        -- Part 4: rule 6 flag
        IF l_flag = 'HIGH_RISK' THEN
            l_score := l_score + 10;
        END IF;

        l_level := CASE WHEN l_score >= 70 THEN 'HIGH' WHEN l_score >= 45 THEN 'MEDIUM' ELSE 'LOW' END;

        say('Busy month     : ' || l_busy_ratio || 'x a normal month here');
        say('Damage rate    : ' || l_dmg_rate || '% here (country: ' || l_nat_rate || '%)');
        say('Large animals  : ' || l_large_pct || '% of strikes this month');
        say('Airport flag   : ' || l_flag);

        -- Most common time of day for strikes here in this month
        BEGIN
            SELECT time_of_day INTO l_time
            FROM  (SELECT time_of_day, COUNT(*) n FROM v_strike_facts
                   WHERE  airport_id = l_airport AND strike_month = l_month AND time_of_day IS NOT NULL
                   GROUP  BY time_of_day ORDER BY n DESC)
            FETCH FIRST 1 ROWS ONLY;
            say('Watch out at   : ' || l_time);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;
        END;

        -- Species to look for, with watched species marked
        say('Species seen here in ' || TRIM(TO_CHAR(p_date, 'Month')) || ':');
        FOR s IN (SELECT f.species_name, COUNT(*) n, SUM(f.damaging_flag) d,
                         MAX(CASE WHEN w.species_id IS NOT NULL THEN ' <- WATCHLIST' END) watched
                  FROM   v_strike_facts f
                  LEFT   JOIN species_watchlist w ON w.species_id = f.species_id
                  WHERE  f.airport_id = l_airport AND f.strike_month = l_month
                  GROUP  BY f.species_name
                  ORDER  BY n DESC FETCH FIRST 3 ROWS ONLY)
        LOOP
            say('   ' || RPAD(SUBSTR(s.species_name, 1, 28), 30) || LPAD(s.n, 6) || ' strikes, '
                || s.d || ' damaging' || s.watched);
        END LOOP;

        -- National forecast for that month (from pkg_predict), if there is one
        BEGIN
            SELECT ROUND(predicted_count) INTO l_forecast
            FROM   strike_predictions
            WHERE  airport_id IS NULL AND actual_count IS NULL
            AND    target_month = TRUNC(p_date, 'MM')
            FETCH FIRST 1 ROWS ONLY;
            say('Country forecast: about ' || l_forecast || ' strikes this month');
        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;
        END;

        say('--------------------------------------------------');
        say('RISK SCORE: ' || l_score || ' / 100  ->  ' || l_level);
        say('ADVICE: ' || CASE l_level
            WHEN 'HIGH'   THEN 'Extra runway patrols before departure, brief crews, be ready to delay.'
            WHEN 'MEDIUM' THEN 'Normal patrols plus one extra check before peak hours.'
            ELSE               'Normal wildlife patrols are enough.' END);

        -- A HIGH briefing is also saved as an alert, so the team sees it later
        IF l_level = 'HIGH' THEN
            INSERT INTO risk_alerts (airport_id, alert_type, message)
            VALUES (l_airport, 'PREFLIGHT_HIGH',
                    'Pre-flight briefing for ' || TO_CHAR(p_date, 'DD Mon YYYY') || ': score ' || l_score || '/100.');
            COMMIT;
        END IF;
    END preflight;

    ------------------------------------------------------------------
    -- Admin adds a species to the watchlist (MANAGE_REFERENCE)
    ------------------------------------------------------------------
    PROCEDURE add_to_watchlist(p_user_id IN NUMBER, p_species_name IN VARCHAR2, p_reason IN VARCHAR2) IS
        l_id species.species_id%TYPE;
    BEGIN
        pkg_security.check_access(p_user_id, 'MANAGE_REFERENCE');
        BEGIN
            SELECT species_id INTO l_id FROM species
            WHERE  UPPER(species_name) = UPPER(p_species_name)
            FETCH FIRST 1 ROWS ONLY;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20061, 'Species ' || p_species_name || ' not found.');
        END;
        INSERT INTO species_watchlist (species_id, reason, added_by)
        VALUES (l_id, p_reason, pkg_security.current_app_user);
        COMMIT;
        DBMS_OUTPUT.PUT_LINE(p_species_name || ' (' || l_id || ') is now on the watchlist.');
    END add_to_watchlist;

END pkg_briefing;
/

------------------------------------------------------------------
-- TESTS: SET SERVEROUTPUT ON, then run each block with Ctrl+Enter (remove the -- first)
------------------------------------------------------------------
-- A. Officer Grace (user 3) briefing for Denver in September
-- EXEC pkg_briefing.preflight(3, 'KDEN', DATE '2026-09-15');
-- B. Analyst Sam (user 4) briefing for Sacramento in December
-- EXEC pkg_briefing.preflight(4, 'KSMF', DATE '2026-12-15');
-- C. A reporter is not allowed: ORA-20002 (rule 1)
-- EXEC pkg_briefing.preflight(2, 'KDEN');
-- D. Admin adds a species to the watchlist
-- EXEC pkg_briefing.add_to_watchlist(1, 'Turkey vulture', 'Large bird, 41% damage rate');
-- E. Watchlist trigger: report a Canada goose at KDEN, then see the new alert
-- DECLARE l_id NUMBER; l_sp VARCHAR2(10);
-- BEGIN
--   SELECT species_id INTO l_sp FROM species WHERE species_name = 'Canada goose';
--   pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', l_sp, 'Climb', 600, 160, 'M', l_id);
-- END;
-- /
-- SELECT alert_type, message FROM risk_alerts ORDER BY alert_id DESC FETCH FIRST 2 ROWS ONLY;
