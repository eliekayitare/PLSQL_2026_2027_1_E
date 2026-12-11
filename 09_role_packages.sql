-- Role-based interface packages (run as EQ_APP after 08_rules_security.sql).
-- Each procedure validates access via pkg_security.begin_action, enforces
-- business rules, and outputs status via DBMS_OUTPUT.

-- ADMIN
CREATE OR REPLACE PACKAGE pkg_admin AS
    PROCEDURE run_load        (p_user_id IN NUMBER, p_file_name IN VARCHAR2);
    PROCEDURE set_user_active (p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_active IN VARCHAR2);
    PROCEDURE set_threshold   (p_user_id IN NUMBER, p_region_name IN VARCHAR2, p_min_mag IN NUMBER);
    PROCEDURE correct_event   (p_user_id IN NUMBER, p_event_id IN VARCHAR2, p_magnitude IN NUMBER);
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

    PROCEDURE run_load (p_user_id IN NUMBER, p_file_name IN VARCHAR2) IS
    BEGIN
        pkg_security.begin_action(p_user_id, 'RUN_LOAD');
        DBMS_OUTPUT.PUT_LINE('Load started by ' || pkg_security.app_user_name);
        pkg_etl.run_full_load(p_file_name);
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END run_load;

    PROCEDURE set_user_active (p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_active IN VARCHAR2) IS
        v_name app_users.username%TYPE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'MANAGE_USERS');

        IF p_active IS NULL OR p_active NOT IN ('Y', 'N') THEN
            RAISE_APPLICATION_ERROR(-20022, 'Active flag must be Y or N.');
        END IF;
        IF p_target_user_id = p_user_id AND p_active = 'N' THEN
            RAISE_APPLICATION_ERROR(-20023, 'You cannot deactivate your own account.');
        END IF;

        UPDATE app_users SET is_active = p_active
        WHERE  user_id = p_target_user_id
        RETURNING username INTO v_name;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20020, 'User ' || p_target_user_id || ' does not exist.');
        END IF;
        COMMIT;

        pkg_ui.ok('User ' || v_name || ' is now ' ||
                  CASE p_active WHEN 'Y' THEN 'ACTIVE' ELSE 'INACTIVE' END || '.');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END set_user_active;

    PROCEDURE set_threshold (p_user_id IN NUMBER, p_region_name IN VARCHAR2, p_min_mag IN NUMBER) IS
        v_region_id NUMBER;
    BEGIN
        pkg_security.begin_action(p_user_id, 'SET_THRESHOLD');

        -- Rule R4
        IF p_min_mag IS NULL
           OR p_min_mag NOT BETWEEN pkg_rules.c_threshold_min AND pkg_rules.c_threshold_max THEN
            RAISE_APPLICATION_ERROR(-20014,
                'Alert threshold ' || NVL(TO_CHAR(p_min_mag), 'NULL') ||
                ' is outside the allowed range ' || pkg_rules.c_threshold_min ||
                ' to ' || pkg_rules.c_threshold_max || ' (rule R4).');
        END IF;

        v_region_id := pkg_security.find_region(p_region_name);

        MERGE INTO alert_thresholds t
        USING (SELECT v_region_id AS region_id, p_min_mag AS min_mag FROM dual) s
        ON    (t.region_id = s.region_id)
        WHEN MATCHED     THEN UPDATE SET t.min_alert_mag = s.min_mag
        WHEN NOT MATCHED THEN INSERT (region_id, min_alert_mag) VALUES (s.region_id, s.min_mag);
        COMMIT;

        pkg_ui.ok('Alert threshold for ' || p_region_name || ' set to M' || p_min_mag || '.');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END set_threshold;

    PROCEDURE correct_event (p_user_id IN NUMBER, p_event_id IN VARCHAR2, p_magnitude IN NUMBER) IS
    BEGIN
        pkg_security.begin_action(p_user_id, 'CORRECT_EVENT');

        IF p_magnitude IS NULL
           OR p_magnitude NOT BETWEEN pkg_rules.c_mag_min AND pkg_rules.c_mag_max THEN
            RAISE_APPLICATION_ERROR(-20011,
                'Magnitude ' || NVL(TO_CHAR(p_magnitude), 'NULL') || ' is not valid (rule R1).');
        END IF;

        UPDATE earthquakes SET magnitude = p_magnitude WHERE event_id = p_event_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20020, 'Event ' || p_event_id || ' was not found.');
        END IF;
        COMMIT;

        pkg_ui.ok('Event ' || p_event_id || ' corrected to M' || p_magnitude ||
                  ' by ' || pkg_security.app_user_name || '.');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END correct_event;

END pkg_admin;
/

-- =====================================================================
-- ANALYST
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_analyst AS
    PROCEDURE record_event (p_user_id IN NUMBER, p_event_id IN VARCHAR2, p_event_time IN TIMESTAMP,
                            p_latitude IN NUMBER, p_longitude IN NUMBER, p_depth_km IN NUMBER,
                            p_magnitude IN NUMBER, p_region_name IN VARCHAR2);
    PROCEDURE review_event (p_user_id IN NUMBER, p_event_id IN VARCHAR2);
    PROCEDURE handle_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER, p_new_status IN VARCHAR2);
    PROCEDURE compute_risk (p_user_id IN NUMBER);
END pkg_analyst;
/

CREATE OR REPLACE PACKAGE BODY pkg_analyst AS

    PROCEDURE record_event (p_user_id IN NUMBER, p_event_id IN VARCHAR2, p_event_time IN TIMESTAMP,
                            p_latitude IN NUMBER, p_longitude IN NUMBER, p_depth_km IN NUMBER,
                            p_magnitude IN NUMBER, p_region_name IN VARCHAR2) IS
        v_region_id NUMBER;
        v_mag_class magnitude_classes.class_name%TYPE;
        v_dep_class depth_classes.class_name%TYPE;
        v_alerts    NUMBER := 0;
    BEGIN
        pkg_security.begin_action(p_user_id, 'RECORD_EVENT');
        pkg_checks.validate_event(p_latitude, p_longitude, p_depth_km, p_magnitude);   -- R1
        v_region_id := pkg_security.find_region(p_region_name);

        BEGIN
            INSERT INTO earthquakes (event_id, event_time, latitude, longitude, depth_km, magnitude,
                                     mag_type_code, region_id, event_type, place_text,
                                     review_status, created_at)
            VALUES (p_event_id, p_event_time, p_latitude, p_longitude, p_depth_km, p_magnitude,
                    'mw', v_region_id, 'earthquake',
                    'Recorded by ' || pkg_security.app_user_name || ', ' || p_region_name,
                    'automatic', SYSTIMESTAMP);
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                RAISE_APPLICATION_ERROR(-20024, 'Event id ' || p_event_id || ' already exists.');
        END;
        COMMIT;

        -- Show what the triggers did automatically
        SELECT mc.class_name, dc.class_name INTO v_mag_class, v_dep_class
        FROM   earthquakes e
        LEFT JOIN magnitude_classes mc ON mc.mag_class_id = e.mag_class_id
        LEFT JOIN depth_classes     dc ON dc.depth_class_id = e.depth_class_id
        WHERE  e.event_id = p_event_id;

        pkg_ui.header('Event recorded');
        pkg_ui.kv('Event',           p_event_id || ' in ' || p_region_name);
        pkg_ui.kv('Magnitude/depth', 'M' || p_magnitude || ', ' || p_depth_km || ' km');
        pkg_ui.kv('Classified as',   v_mag_class || ' / ' || v_dep_class || '   (trigger)');
        FOR a IN (SELECT alert_id, alert_level FROM alerts WHERE event_id = p_event_id) LOOP
            pkg_ui.kv('Alert created', '#' || a.alert_id || ' ' || a.alert_level || '   (trigger)');
            v_alerts := v_alerts + 1;
        END LOOP;
        IF v_alerts = 0 THEN
            pkg_ui.kv('Alert created', 'none (below the region threshold)');
        END IF;
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END record_event;

    PROCEDURE review_event (p_user_id IN NUMBER, p_event_id IN VARCHAR2) IS
        v_status earthquakes.review_status%TYPE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'REVIEW_EVENT');

        BEGIN
            SELECT review_status INTO v_status
            FROM   earthquakes WHERE event_id = p_event_id FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20020, 'Event ' || p_event_id || ' was not found.');
        END;

        IF v_status = 'reviewed' THEN
            RAISE_APPLICATION_ERROR(-20021, 'Event ' || p_event_id || ' is already reviewed.');
        END IF;

        UPDATE earthquakes SET review_status = 'reviewed' WHERE event_id = p_event_id;
        COMMIT;

        pkg_ui.ok('Event ' || p_event_id || ' reviewed by ' || pkg_security.app_user_name ||
                  '. It is now locked (rule R5).');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END review_event;

    PROCEDURE handle_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER, p_new_status IN VARCHAR2) IS
        v_status alerts.status%TYPE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'HANDLE_ALERT');

        IF p_new_status IS NULL OR p_new_status NOT IN ('ACK', 'CLOSED') THEN
            RAISE_APPLICATION_ERROR(-20022, 'Alert status must be ACK or CLOSED.');
        END IF;

        BEGIN
            SELECT status INTO v_status FROM alerts WHERE alert_id = p_alert_id FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20020, 'Alert ' || p_alert_id || ' was not found.');
        END;

        IF v_status = 'CLOSED' THEN
            RAISE_APPLICATION_ERROR(-20021, 'Alert ' || p_alert_id || ' is already closed.');
        ELSIF v_status = p_new_status THEN
            RAISE_APPLICATION_ERROR(-20021, 'Alert ' || p_alert_id || ' is already ' || v_status || '.');
        END IF;

        UPDATE alerts SET status = p_new_status, handled_by = p_user_id WHERE alert_id = p_alert_id;
        COMMIT;

        pkg_ui.ok('Alert ' || p_alert_id || ' changed from ' || v_status || ' to ' || p_new_status || '.');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END handle_alert;

    -- Risk per region from the history (only real earthquakes, rule R2).
    -- A rising level fires trg_risk_escalation, which creates plans (rule R7).
    PROCEDURE compute_risk (p_user_id IN NUMBER) IS
        v_dmg_mag   NUMBER := pkg_rules.c_damaging_mag;
        v_shallow   NUMBER := pkg_rules.c_shallow_depth_km;
        v_crit_py   NUMBER := pkg_rules.c_critical_per_year;
        v_high_py   NUMBER := pkg_rules.c_high_per_year;
        v_med_py    NUMBER := pkg_rules.c_medium_per_year;
        v_crit_mag  NUMBER := pkg_rules.c_critical_max_mag;
        v_high_mag  NUMBER := pkg_rules.c_high_max_mag;
        v_plans_before NUMBER;
        v_plans_after  NUMBER;
    BEGIN
        pkg_security.begin_action(p_user_id, 'COMPUTE_RISK');
        SELECT COUNT(*) INTO v_plans_before FROM preparedness_plans;

        MERGE INTO region_risk t
        USING (
            WITH span AS (
                SELECT GREATEST(MONTHS_BETWEEN(CAST(MAX(event_time) AS DATE),
                                               CAST(MIN(event_time) AS DATE)) / 12, 1) AS years
                FROM   earthquakes WHERE event_type = 'earthquake'
            ),
            agg AS (
                SELECT region_id,
                       SUM(CASE WHEN magnitude >= v_dmg_mag AND depth_km < v_shallow
                                THEN 1 ELSE 0 END)                                  AS dmg,
                       MAX(magnitude)                                               AS max_mag,
                       ROUND(100 * AVG(CASE WHEN depth_km < v_shallow THEN 1 ELSE 0 END), 2) AS shallow_pct
                FROM   earthquakes
                WHERE  event_type = 'earthquake'
                GROUP  BY region_id
            ),
            scored AS (
                SELECT a.region_id, a.dmg, ROUND(a.dmg / s.years, 2) AS per_year,
                       a.max_mag, a.shallow_pct
                FROM   agg a CROSS JOIN span s
            )
            SELECT region_id, dmg, per_year, max_mag, shallow_pct,
                   ROUND(per_year * 10 + NVL(max_mag, 0) * 5 + NVL(shallow_pct, 0) / 10, 2) AS score,
                   CASE WHEN per_year >= v_crit_py OR max_mag >= v_crit_mag THEN 'CRITICAL'
                        WHEN per_year >= v_high_py OR max_mag >= v_high_mag THEN 'HIGH'
                        WHEN per_year >= v_med_py                           THEN 'MEDIUM'
                        ELSE 'LOW' END AS lvl
            FROM   scored
        ) s
        ON (t.region_id = s.region_id)
        WHEN MATCHED THEN UPDATE SET
            t.damaging_events = s.dmg, t.damaging_per_year = s.per_year,
            t.max_magnitude = s.max_mag, t.shallow_share_pct = s.shallow_pct,
            t.risk_score = s.score, t.risk_level = s.lvl, t.computed_at = SYSTIMESTAMP
        WHEN NOT MATCHED THEN INSERT
            (region_id, damaging_events, damaging_per_year, max_magnitude,
             shallow_share_pct, risk_score, risk_level)
            VALUES (s.region_id, s.dmg, s.per_year, s.max_mag, s.shallow_pct, s.score, s.lvl);
        COMMIT;

        SELECT COUNT(*) INTO v_plans_after FROM preparedness_plans;

        pkg_ui.header('Region risk computed by ' || pkg_security.app_user_name);
        FOR r IN (SELECT risk_level, COUNT(*) AS cnt FROM region_risk
                  GROUP BY risk_level
                  ORDER BY CASE risk_level WHEN 'CRITICAL' THEN 1 WHEN 'HIGH' THEN 2
                                           WHEN 'MEDIUM' THEN 3 ELSE 4 END) LOOP
            pkg_ui.kv(r.risk_level || ' regions', r.cnt);
        END LOOP;
        pkg_ui.sep;
        pkg_ui.kv('New preparedness plans', (v_plans_after - v_plans_before) || '   (trigger, rule R7)');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END compute_risk;

END pkg_analyst;
/

-- =====================================================================
-- OFFICER
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_officer AS
    PROCEDURE watch_region  (p_user_id IN NUMBER, p_region_name IN VARCHAR2);
    PROCEDURE my_alerts     (p_user_id IN NUMBER);
    PROCEDURE my_plans      (p_user_id IN NUMBER);
    PROCEDURE start_plan    (p_user_id IN NUMBER, p_plan_id IN NUMBER);
    PROCEDURE complete_plan (p_user_id IN NUMBER, p_plan_id IN NUMBER, p_note IN VARCHAR2);
END pkg_officer;
/

CREATE OR REPLACE PACKAGE BODY pkg_officer AS

    PROCEDURE watch_region (p_user_id IN NUMBER, p_region_name IN VARCHAR2) IS
        v_region_id NUMBER;
        v_count     NUMBER;
    BEGIN
        pkg_security.begin_action(p_user_id, 'WATCH_REGION');
        v_region_id := pkg_security.find_region(p_region_name);

        SELECT COUNT(*) INTO v_count FROM user_watchlist WHERE user_id = p_user_id;
        IF v_count >= pkg_rules.c_max_watch THEN
            RAISE_APPLICATION_ERROR(-20018,
                'You already watch ' || v_count || ' regions, the maximum is ' || pkg_rules.c_max_watch || '.');
        END IF;

        BEGIN
            INSERT INTO user_watchlist (user_id, region_id) VALUES (p_user_id, v_region_id);
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                RAISE_APPLICATION_ERROR(-20019, 'You already watch ' || p_region_name || '.');
        END;
        COMMIT;

        pkg_ui.ok(pkg_security.app_user_name || ' now watches ' || p_region_name || '.');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END watch_region;

    PROCEDURE my_alerts (p_user_id IN NUMBER) IS
        v_found BOOLEAN := FALSE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'VIEW_ALERTS');
        pkg_ui.header('Alerts in regions watched by ' || pkg_security.app_user_name);
        DBMS_OUTPUT.PUT_LINE(RPAD('ID', 7) || RPAD('LEVEL', 9) || RPAD('STATUS', 8) ||
                             RPAD('REGION', 22) || RPAD('MAG', 6) || RPAD('DEPTH', 8) || 'TIME (UTC)');
        pkg_ui.sep;
        FOR r IN (SELECT a.alert_id, a.alert_level, a.status, g.region_name,
                         e.magnitude, e.depth_km, TO_CHAR(e.event_time, 'YYYY-MM-DD HH24:MI') AS t
                  FROM   alerts a
                  JOIN   earthquakes e ON e.event_id = a.event_id
                  JOIN   regions g     ON g.region_id = a.region_id
                  WHERE  a.region_id IN (SELECT region_id FROM user_watchlist WHERE user_id = p_user_id)
                  ORDER  BY e.event_time DESC
                  FETCH FIRST 20 ROWS ONLY) LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.alert_id, 7) || RPAD(r.alert_level, 9) || RPAD(r.status, 8) ||
                                 RPAD(SUBSTR(r.region_name, 1, 21), 22) || RPAD(r.magnitude, 6) ||
                                 RPAD(NVL(TO_CHAR(r.depth_km), '-'), 8) || r.t);
        END LOOP;
        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No alerts in your watched regions.');
        END IF;
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END my_alerts;

    PROCEDURE my_plans (p_user_id IN NUMBER) IS
        v_found BOOLEAN := FALSE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'MANAGE_PLAN');
        pkg_ui.header('Open preparedness plans in regions watched by ' || pkg_security.app_user_name);
        DBMS_OUTPUT.PUT_LINE(RPAD('PLAN', 6) || RPAD('REGION', 18) || RPAD('LEVEL', 10) ||
                             RPAD('STATUS', 13) || RPAD('DUE', 12) || 'ACTION');
        pkg_ui.sep;
        FOR r IN (SELECT p.plan_id, g.region_name, p.risk_level, p.status, p.due_date,
                         a.action_text
                  FROM   preparedness_plans p
                  JOIN   regions g ON g.region_id = p.region_id
                  JOIN   preparedness_actions a ON a.action_id = p.action_id
                  WHERE  p.status <> 'COMPLETED'
                  AND    p.region_id IN (SELECT region_id FROM user_watchlist WHERE user_id = p_user_id)
                  ORDER  BY p.due_date, p.plan_id) LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.plan_id, 6) || RPAD(SUBSTR(r.region_name, 1, 17), 18) ||
                                 RPAD(r.risk_level, 10) || RPAD(r.status, 13) ||
                                 RPAD(TO_CHAR(r.due_date, 'YYYY-MM-DD') ||
                                      CASE WHEN r.due_date < TRUNC(SYSDATE) THEN '!' END, 12) ||
                                 SUBSTR(r.action_text, 1, 45));
        END LOOP;
        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No open plans in your watched regions.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('(! = overdue)');
        END IF;
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END my_plans;

    PROCEDURE start_plan (p_user_id IN NUMBER, p_plan_id IN NUMBER) IS
        v_status preparedness_plans.status%TYPE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'MANAGE_PLAN');

        BEGIN
            SELECT status INTO v_status FROM preparedness_plans WHERE plan_id = p_plan_id FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20020, 'Plan ' || p_plan_id || ' was not found.');
        END;

        IF v_status <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(-20021,
                'Plan ' || p_plan_id || ' is ' || v_status || '. Only OPEN plans can be started.');
        END IF;

        UPDATE preparedness_plans SET status = 'IN_PROGRESS', assigned_to = p_user_id
        WHERE  plan_id = p_plan_id;
        COMMIT;

        pkg_ui.ok('Plan ' || p_plan_id || ' started by ' || pkg_security.app_user_name || '.');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END start_plan;

    PROCEDURE complete_plan (p_user_id IN NUMBER, p_plan_id IN NUMBER, p_note IN VARCHAR2) IS
        v_status preparedness_plans.status%TYPE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'MANAGE_PLAN');

        BEGIN
            SELECT status INTO v_status FROM preparedness_plans WHERE plan_id = p_plan_id FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20020, 'Plan ' || p_plan_id || ' was not found.');
        END;

        IF v_status = 'COMPLETED' THEN
            RAISE_APPLICATION_ERROR(-20021, 'Plan ' || p_plan_id || ' is already completed.');
        END IF;

        -- Rule R6 (note required) is enforced by trg_plan_rules
        UPDATE preparedness_plans
        SET    status = 'COMPLETED', completion_note = p_note,
               assigned_to = NVL(assigned_to, p_user_id)
        WHERE  plan_id = p_plan_id;
        COMMIT;

        pkg_ui.ok('Plan ' || p_plan_id || ' completed by ' || pkg_security.app_user_name || '.');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN ROLLBACK; pkg_security.end_action; RAISE;
    END complete_plan;

END pkg_officer;
/

-- =====================================================================
-- REPORTS (every role)
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_reports AS
    PROCEDURE top_risk_regions (p_user_id IN NUMBER, p_top IN NUMBER DEFAULT 10);
    PROCEDURE region_summary   (p_user_id IN NUMBER, p_region_name IN VARCHAR2);
END pkg_reports;
/

CREATE OR REPLACE PACKAGE BODY pkg_reports AS

    PROCEDURE top_risk_regions (p_user_id IN NUMBER, p_top IN NUMBER DEFAULT 10) IS
        v_found BOOLEAN := FALSE;
    BEGIN
        pkg_security.begin_action(p_user_id, 'VIEW_REPORTS');
        pkg_ui.header('Top ' || p_top || ' regions to prepare first');
        DBMS_OUTPUT.PUT_LINE(RPAD('#', 4) || RPAD('REGION', 26) || RPAD('LEVEL', 10) ||
                             LPAD('DMG/YR', 8) || LPAD('MAX M', 7) || LPAD('SHALLOW%', 10) || LPAD('SCORE', 9));
        pkg_ui.sep;
        FOR r IN (SELECT ROWNUM AS rn, x.* FROM (
                      SELECT g.region_name, k.risk_level, k.damaging_per_year,
                             k.max_magnitude, k.shallow_share_pct, k.risk_score
                      FROM   region_risk k JOIN regions g ON g.region_id = k.region_id
                      ORDER  BY k.risk_score DESC) x
                  WHERE ROWNUM <= p_top) LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.rn, 4) || RPAD(SUBSTR(r.region_name, 1, 25), 26) ||
                                 RPAD(r.risk_level, 10) ||
                                 LPAD(TO_CHAR(r.damaging_per_year, 'FM990.00'), 8) ||
                                 LPAD(TO_CHAR(r.max_magnitude, 'FM90.0'), 7) ||
                                 LPAD(TO_CHAR(r.shallow_share_pct, 'FM990.0'), 10) ||
                                 LPAD(TO_CHAR(r.risk_score, 'FM9990.0'), 9));
        END LOOP;
        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No risk data yet. An analyst must run pkg_analyst.compute_risk.');
        END IF;
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END top_risk_regions;

    PROCEDURE region_summary (p_user_id IN NUMBER, p_region_name IN VARCHAR2) IS
        v_region_id NUMBER;
        v_events    NUMBER;
        v_max       NUMBER;
        v_first     TIMESTAMP;
        v_last      TIMESTAMP;
        v_level     VARCHAR2(10);
        v_open      NUMBER;
        v_alerts    NUMBER;
    BEGIN
        pkg_security.begin_action(p_user_id, 'VIEW_REPORTS');
        v_region_id := pkg_security.find_region(p_region_name);

        SELECT COUNT(*), MAX(magnitude), MIN(event_time), MAX(event_time)
        INTO   v_events, v_max, v_first, v_last
        FROM   earthquakes WHERE region_id = v_region_id AND event_type = 'earthquake';

        SELECT MAX(risk_level) INTO v_level FROM region_risk WHERE region_id = v_region_id;
        SELECT COUNT(*) INTO v_open   FROM preparedness_plans
        WHERE  region_id = v_region_id AND status <> 'COMPLETED';
        SELECT COUNT(*) INTO v_alerts FROM alerts
        WHERE  region_id = v_region_id AND status <> 'CLOSED';

        pkg_ui.header('Region summary: ' || p_region_name);
        pkg_ui.kv('Earthquakes recorded', v_events);
        pkg_ui.kv('Strongest magnitude',  NVL(TO_CHAR(v_max), '-'));
        pkg_ui.kv('Period',               TO_CHAR(v_first, 'YYYY-MM-DD') || ' to ' || TO_CHAR(v_last, 'YYYY-MM-DD'));
        pkg_ui.kv('Risk level',           NVL(v_level, 'not computed'));
        pkg_ui.kv('Open alerts',          v_alerts);
        pkg_ui.kv('Unfinished plans',     v_open);
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END region_summary;

END pkg_reports;
/
