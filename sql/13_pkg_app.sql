-- 13_pkg_app.sql  (run in the wildlife connection, with F5)
-- The user interface (Option B): a text "app" inside SQL Developer.
-- The user logs in once, sees a menu of only the actions their role allows,
-- and then calls short commands. Every command calls the packages we already
-- built (pkg_security, pkg_strike, pkg_predict), so all rules still apply.
--
-- Error numbers used here:
--   -20050 not logged in            -20052 admin cannot deactivate own account
--   -20051 username not found       -20053 role name not valid

CREATE OR REPLACE PACKAGE pkg_app AS
    -- Session
    PROCEDURE login(p_username IN VARCHAR2);
    PROCEDURE logout;
    PROCEDURE menu;

    -- Reporter
    PROCEDURE report_strike(p_date IN DATE, p_airport IN VARCHAR2, p_aircraft IN VARCHAR2,
                            p_species IN VARCHAR2, p_phase IN VARCHAR2 DEFAULT NULL,
                            p_height IN NUMBER DEFAULT NULL, p_speed IN NUMBER DEFAULT NULL,
                            p_damage IN VARCHAR2 DEFAULT 'N');
    PROCEDURE my_strikes;

    -- Wildlife Officer and Safety Analyst
    PROCEDURE my_queue;                                  -- strikes waiting for me
    PROCEDURE review(p_strike_id IN NUMBER, p_note IN VARCHAR2);
    PROCEDURE close_strike(p_strike_id IN NUMBER);
    PROCEDURE airport_risk(p_airport IN VARCHAR2 DEFAULT NULL);
    PROCEDURE forecast;

    -- Admin
    PROCEDURE add_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                       p_role IN VARCHAR2, p_home_airport IN VARCHAR2 DEFAULT NULL);
    PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2);
END pkg_app;
/

CREATE OR REPLACE PACKAGE BODY pkg_app AS

    -- Who is logged in. A package variable lives for the whole session,
    -- so the user logs in once and every command knows who they are.
    g_user_id   app_users.user_id%TYPE;
    g_username  app_users.username%TYPE;

    ------------------------------------------------------------------
    -- Small helpers
    ------------------------------------------------------------------
    PROCEDURE say(p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_text);
    END say;

    -- Stops with -20050 if nobody is logged in, otherwise returns the user id
    FUNCTION me RETURN NUMBER IS
    BEGIN
        IF g_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20050, 'Please log in first: EXEC pkg_app.login(''your_username'');');
        END IF;
        RETURN g_user_id;
    END me;

    -- Every command ends here when something goes wrong: undo, and show a clear message
    PROCEDURE show_error IS
    BEGIN
        ROLLBACK;
        say('*** NOT DONE: ' || REGEXP_REPLACE(SQLERRM, '^ORA-[0-9]+: ', ''));
    END show_error;

    ------------------------------------------------------------------
    -- Session
    ------------------------------------------------------------------
    PROCEDURE login(p_username IN VARCHAR2) IS
        l_id      app_users.user_id%TYPE;
        l_name    app_users.full_name%TYPE;
        l_status  app_users.status%TYPE;
        l_role    roles.role_name%TYPE;
    BEGIN
        g_user_id := NULL;
        BEGIN
            SELECT u.user_id, u.full_name, u.status, r.role_name
            INTO   l_id, l_name, l_status, l_role
            FROM   app_users u JOIN roles r ON r.role_id = u.role_id
            WHERE  u.username = LOWER(p_username);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20051, 'Username ' || p_username || ' not found.');
        END;

        IF l_status <> 'ACTIVE' THEN                         -- rule 1
            RAISE_APPLICATION_ERROR(-20001, 'Your account (' || LOWER(p_username) || ') is inactive. Contact the admin.');
        END IF;

        g_user_id  := l_id;
        g_username := LOWER(p_username);
        say('Welcome ' || l_name || ' (' || l_role || ').');
        menu;
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END login;

    PROCEDURE logout IS
    BEGIN
        say('Goodbye ' || NVL(g_username, 'guest') || '.');
        g_user_id  := NULL;
        g_username := NULL;
    END logout;

    -- The menu is built from ROLE_PERMISSIONS, so each role only sees its own actions
    PROCEDURE menu IS
        l_user NUMBER;
    BEGIN
        l_user := me;
        say('');
        say('==== WILDLIFE STRIKE SYSTEM ==== logged in as ' || g_username);
        say('What you can do:');
        FOR p IN (SELECT rp.action_name
                  FROM   role_permissions rp
                  JOIN   app_users u ON u.role_id = rp.role_id
                  WHERE  u.user_id = l_user
                  ORDER  BY rp.action_name)
        LOOP
            say('  ' || RPAD(p.action_name, 18) ||
                CASE p.action_name
                    WHEN 'SUBMIT_STRIKE'     THEN 'EXEC pkg_app.report_strike(DATE ''2026-12-01'', ''KDEN'', ''B-737-300'', ''UNKBM'', ''Approach'', 500, 140, ''N'');'
                    WHEN 'VIEW_OWN_STRIKES'  THEN 'EXEC pkg_app.my_strikes;'
                    WHEN 'REVIEW_STRIKE'     THEN 'EXEC pkg_app.my_queue;   then   EXEC pkg_app.review(strike_id, ''note'');'
                    WHEN 'RECORD_ACTION'     THEN '(saved with every review note)'
                    WHEN 'CLOSE_STRIKE'      THEN 'EXEC pkg_app.my_queue;   then   EXEC pkg_app.close_strike(strike_id);'
                    WHEN 'VIEW_AIRPORT_RISK' THEN 'EXEC pkg_app.airport_risk(''KDEN'');'
                    WHEN 'RUN_PREDICTION'    THEN 'EXEC pkg_app.forecast;'
                    WHEN 'RUN_REPORTS'       THEN 'SELECT * FROM v_q1_airport_damage;  (views v_q1 .. v_q5)'
                    WHEN 'MANAGE_USERS'      THEN 'EXEC pkg_app.add_user(...);  EXEC pkg_app.set_user_status(''name'', ''INACTIVE'');'
                    WHEN 'MANAGE_REFERENCE'  THEN '(reference tables: airports, species, aircraft_types)'
                    WHEN 'RUN_LOAD'          THEN 'EXEC pkg_load.run_load;'
                END);
        END LOOP;
        say('  ' || RPAD('LOGOUT', 18) || 'EXEC pkg_app.logout;');
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END menu;

    ------------------------------------------------------------------
    -- Reporter
    ------------------------------------------------------------------
    PROCEDURE report_strike(p_date IN DATE, p_airport IN VARCHAR2, p_aircraft IN VARCHAR2,
                            p_species IN VARCHAR2, p_phase IN VARCHAR2 DEFAULT NULL,
                            p_height IN NUMBER DEFAULT NULL, p_speed IN NUMBER DEFAULT NULL,
                            p_damage IN VARCHAR2 DEFAULT 'N') IS
        l_id NUMBER;
    BEGIN
        -- pkg_strike checks access (rule 1) and the data rules (rules 2 and 3)
        pkg_strike.submit_strike(me, p_date, p_airport, p_aircraft, p_species,
                                 p_phase, p_height, p_speed, p_damage, l_id);
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END report_strike;

    PROCEDURE my_strikes IS
    BEGIN
        pkg_strike.view_my_strikes(me);
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END my_strikes;

    ------------------------------------------------------------------
    -- Officer and analyst
    ------------------------------------------------------------------
    -- Officer: open strikes at their airport. Analyst: strikes ready to close.
    PROCEDURE my_queue IS
        l_user     NUMBER;
        l_role     roles.role_name%TYPE;
        l_airport  app_users.home_airport_id%TYPE;
        l_found    BOOLEAN := FALSE;
    BEGIN
        l_user := me;
        SELECT r.role_name, u.home_airport_id INTO l_role, l_airport
        FROM   app_users u JOIN roles r ON r.role_id = u.role_id
        WHERE  u.user_id = l_user;

        IF l_role = 'WILDLIFE_OFFICER' THEN
            pkg_security.check_access(l_user, 'REVIEW_STRIKE');
            say('Strikes waiting for review at ' || l_airport || ':');
        ELSE
            pkg_security.check_access(l_user, 'CLOSE_STRIKE');   -- only analysts get past here
            say('Strikes waiting to be closed:');
        END IF;

        say(RPAD('STRIKE', 10) || RPAD('DATE', 13) || RPAD('AIRPORT', 9) || RPAD('DMG', 5) || 'STATUS');
        say(RPAD('-', 60, '-'));
        FOR r IN (SELECT strike_id, strike_date, airport_id, damage_code, status
                  FROM   strikes
                  WHERE  (l_role = 'WILDLIFE_OFFICER'
                          AND airport_id = l_airport
                          AND status IN ('PENDING_REVIEW', 'NEEDS_ANALYST_REVIEW'))
                  OR     (l_role = 'SAFETY_ANALYST'
                          AND status IN ('REVIEWED', 'NEEDS_ANALYST_REVIEW'))
                  ORDER  BY strike_id DESC
                  FETCH FIRST 20 ROWS ONLY)
        LOOP
            l_found := TRUE;
            say(RPAD(r.strike_id, 10) || RPAD(TO_CHAR(r.strike_date, 'DD-MON-YYYY'), 13)
                || RPAD(r.airport_id, 9) || RPAD(NVL(r.damage_code, '-'), 5) || r.status);
        END LOOP;
        IF NOT l_found THEN
            say('Nothing waiting. Good job.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END my_queue;

    PROCEDURE review(p_strike_id IN NUMBER, p_note IN VARCHAR2) IS
    BEGIN
        pkg_strike.review_strike(me, p_strike_id, p_note);
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END review;

    PROCEDURE close_strike(p_strike_id IN NUMBER) IS
    BEGIN
        pkg_strike.close_strike(me, p_strike_id);
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END close_strike;

    -- A short risk card for one airport (officer: their own airport by default)
    PROCEDURE airport_risk(p_airport IN VARCHAR2 DEFAULT NULL) IS
        l_user     NUMBER;
        l_airport  airports.airport_id%TYPE;
        l_name     airports.airport_name%TYPE;
        l_flag     airports.risk_flag%TYPE;
        l_total    NUMBER;
        l_damage   NUMBER;
    BEGIN
        l_user := me;
        pkg_security.check_access(l_user, 'VIEW_AIRPORT_RISK');

        IF p_airport IS NULL THEN
            SELECT home_airport_id INTO l_airport FROM app_users WHERE user_id = l_user;
        ELSE
            l_airport := UPPER(p_airport);
        END IF;

        BEGIN
            SELECT airport_name, risk_flag INTO l_name, l_flag
            FROM   airports WHERE airport_id = l_airport;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20012, 'Airport ' || NVL(l_airport, '(none)') || ' is not a known airport.');
        END;

        SELECT COUNT(*), NVL(SUM(damaging_flag), 0) INTO l_total, l_damage
        FROM   v_strike_facts WHERE airport_id = l_airport;

        say('==== RISK CARD: ' || l_airport || ' ' || l_name || ' ====');
        say('Risk flag        : ' || l_flag);
        say('Total strikes    : ' || TO_CHAR(l_total, 'FM999,999'));
        say('Damaging strikes : ' || l_damage || ' (' ||
            CASE WHEN l_total = 0 THEN 0 ELSE ROUND(100 * l_damage / l_total, 1) END || '%)');

        say('Top 3 species here:');
        FOR s IN (SELECT species_name, COUNT(*) n
                  FROM   v_strike_facts WHERE airport_id = l_airport
                  GROUP  BY species_name ORDER BY n DESC FETCH FIRST 3 ROWS ONLY)
        LOOP
            say('   ' || RPAD(SUBSTR(s.species_name, 1, 30), 32) || s.n);
        END LOOP;

        say('Busiest months here:');
        FOR m IN (SELECT strike_month, COUNT(*) n
                  FROM   v_strike_facts WHERE airport_id = l_airport
                  GROUP  BY strike_month ORDER BY n DESC FETCH FIRST 3 ROWS ONLY)
        LOOP
            say('   ' || RPAD(TO_CHAR(TO_DATE(m.strike_month, 'MM'), 'Month'), 12) || m.n);
        END LOOP;
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END airport_risk;

    PROCEDURE forecast IS
        l_user NUMBER;
    BEGIN
        l_user := me;
        pkg_security.check_access(l_user, 'RUN_PREDICTION');
        pkg_predict.forecast_next_months(l_user, 6);   -- uses the winner of evaluate_methods
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END forecast;

    ------------------------------------------------------------------
    -- Admin
    ------------------------------------------------------------------
    PROCEDURE add_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                       p_role IN VARCHAR2, p_home_airport IN VARCHAR2 DEFAULT NULL) IS
        l_role_id roles.role_id%TYPE;
        l_new_id  app_users.user_id%TYPE;
    BEGIN
        pkg_security.check_access(me, 'MANAGE_USERS');

        BEGIN
            SELECT role_id INTO l_role_id FROM roles WHERE role_name = UPPER(p_role);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20053, 'Role ' || p_role
                    || ' not valid. Use REPORTER, WILDLIFE_OFFICER, SAFETY_ANALYST or ADMIN.');
        END;

        l_new_id := app_users_seq.NEXTVAL;
        INSERT INTO app_users (user_id, username, full_name, role_id, home_airport_id, status)
        VALUES (l_new_id, LOWER(p_username), p_full_name, l_role_id, UPPER(p_home_airport), 'ACTIVE');
        COMMIT;
        say('User ' || LOWER(p_username) || ' added with id ' || l_new_id || ' as ' || UPPER(p_role) || '.');
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END add_user;

    -- Rule 5: users are never deleted, only made INACTIVE
    PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2) IS
    BEGIN
        pkg_security.check_access(me, 'MANAGE_USERS');

        IF LOWER(p_username) = g_username AND UPPER(p_status) = 'INACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20052, 'You cannot deactivate your own account.');
        END IF;

        UPDATE app_users SET status = UPPER(p_status) WHERE username = LOWER(p_username);
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20051, 'Username ' || p_username || ' not found.');
        END IF;
        COMMIT;
        say('User ' || LOWER(p_username) || ' is now ' || UPPER(p_status) || '.');
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END set_user_status;

END pkg_app;
/

------------------------------------------------------------------
-- DEMO SCRIPT: SET SERVEROUTPUT ON, then run each line with Ctrl+Enter
------------------------------------------------------------------
-- 1. Reporter: log in, see the menu, report a strike, see it
-- EXEC pkg_app.login('reporter_ali');
-- EXEC pkg_app.report_strike(SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Climb', 800, 150, 'S');   -- S = substantial damage
-- EXEC pkg_app.my_strikes;
-- EXEC pkg_app.close_strike(2000000);                 -- NOT DONE: reporter cannot close (rule 1)
--
-- 2. Officer at KDEN: see the queue, review the new strike
-- EXEC pkg_app.login('officer_grace');
-- EXEC pkg_app.my_queue;
-- EXEC pkg_app.review(<id from the queue>, 'Goose remains removed, runway checked.');
-- EXEC pkg_app.airport_risk;                   -- risk card for KDEN
--
-- 3. Analyst: close it, run the forecast
-- EXEC pkg_app.login('analyst_sam');
-- EXEC pkg_app.my_queue;
-- EXEC pkg_app.close_strike(<same id>);
-- EXEC pkg_app.airport_risk('KSMF');
-- EXEC pkg_app.forecast;
--
-- 4. Admin: add a user, deactivate the old reporter
-- EXEC pkg_app.login('admin_yousif');
-- EXEC pkg_app.add_user('reporter_neza', 'Neza Uwase', 'REPORTER');
-- EXEC pkg_app.set_user_status('reporter_ali', 'INACTIVE');
-- EXEC pkg_app.login('reporter_ali');          -- NOT DONE: account is inactive
-- EXEC pkg_app.login('admin_yousif');
-- EXEC pkg_app.set_user_status('reporter_ali', 'ACTIVE');
