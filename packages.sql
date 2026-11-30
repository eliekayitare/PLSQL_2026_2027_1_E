SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- =============================================================================
-- STEP 1: PACKAGE SPECIFICATION
-- =============================================================================
CREATE OR REPLACE PACKAGE afritour_core_pkg AS

    e_user_not_found      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_not_found, -20001);
    

    e_user_inactive       EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_inactive, -20002);

    e_unauthorized_role   EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unauthorized_role, -20003);

    e_invalid_rule_value  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_rule_value, -20004);

    PROCEDURE view_least_visited_countries(
        p_caller_id IN users.user_id%TYPE,
        p_top_n     IN NUMBER DEFAULT 10
    );

    PROCEDURE view_promotion_strategies(
        p_caller_id  IN users.user_id%TYPE,
        p_focus_area IN VARCHAR2 DEFAULT 'ALL'
    );

    PROCEDURE view_country_forecast(
        p_caller_id  IN users.user_id%TYPE,
        p_country_id IN countries.country_id%TYPE
    );

    PROCEDURE update_alert_threshold(
        p_caller_id    IN users.user_id%TYPE,
        p_new_arrivals IN alert_thresholds.min_annual_arrivals%TYPE,
        p_new_growth   IN alert_thresholds.min_growth_pct%TYPE
    );

    PROCEDURE view_rejected_records_report(
        p_caller_id IN users.user_id%TYPE,
        p_sample_n  IN NUMBER DEFAULT 5
    );

    PROCEDURE toggle_user_status(
        p_caller_id   IN users.user_id%TYPE,
        p_target_user IN users.user_id%TYPE,
        p_new_status  IN users.is_active%TYPE
    );

    PROCEDURE view_audit_log(
        p_caller_id IN users.user_id%TYPE,
        p_limit     IN NUMBER DEFAULT 15
    );
    
        PROCEDURE generate_tourism_forecasts(
        p_caller_id   IN users.user_id%TYPE,
        p_target_year IN NUMBER DEFAULT 2025
    );


END afritour_core_pkg;
/

SHOW ERRORS PACKAGE afritour_core_pkg;

-- =============================================================================
-- STEP 2: PACKAGE BODY
-- =============================================================================
CREATE OR REPLACE PACKAGE BODY afritour_core_pkg AS

    PROCEDURE verify_user_access(
        p_caller_id     IN users.user_id%TYPE,
        p_allowed_roles IN VARCHAR2
    ) IS
        v_is_active users.is_active%TYPE;
        v_role_name roles.role_name%TYPE;
    BEGIN
        BEGIN
            SELECT u.is_active, r.role_name
              INTO v_is_active, v_role_name
              FROM users u
              JOIN roles r ON u.role_id = r.role_id
             WHERE u.user_id = p_caller_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20001, 'ACCESS DENIED: User ID ' || p_caller_id || ' does not exist.');
        END;

        IF UPPER(v_is_active) <> 'Y' THEN
            RAISE_APPLICATION_ERROR(-20002, 'ACCESS DENIED: User ID ' || p_caller_id || ' is currently INACTIVE.');
        END IF;

        IF INSTR(',' || UPPER(p_allowed_roles) || ',', ',' || UPPER(v_role_name) || ',') = 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'UNAUTHORIZED ROLE: Role [' || v_role_name || '] cannot run this action.');
        END IF;
    END verify_user_access;

    PROCEDURE view_least_visited_countries(
        p_caller_id IN users.user_id%TYPE,
        p_top_n     IN NUMBER DEFAULT 10
    ) IS
        CURSOR c_under_visited IS
            SELECT c.country_name,
                   r.region_name,
                   NVL(c.dominant_asset_type, 'Mixed') AS asset_type,
                   ROUND(AVG(ts.tourist_arrivals))     AS avg_arrivals
              FROM countries c
              JOIN regions r ON c.region_id = r.region_id
              JOIN tourism_stats ts ON c.country_id = ts.country_id
             GROUP BY c.country_name, r.region_name, c.dominant_asset_type
             ORDER BY avg_arrivals ASC
             FETCH FIRST p_top_n ROWS ONLY;
    BEGIN
        verify_user_access(p_caller_id, 'Analyst,Officer,Admin');

        DBMS_OUTPUT.PUT_LINE('===========================================================================');
        DBMS_OUTPUT.PUT_LINE('AFRITOUR PULSE: TOP ' || p_top_n || ' UNDER-VISITED AFRICAN COUNTRIES');
        DBMS_OUTPUT.PUT_LINE('===========================================================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Country', 24) || RPAD('Region', 18) || RPAD('Asset Focus', 14) || 'Avg Arrivals');
        DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------------');

        FOR rec IN c_under_visited LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.country_name, 24) ||
                RPAD(rec.region_name, 18) ||
                RPAD(rec.asset_type, 14) ||
                TO_CHAR(rec.avg_arrivals, '999,999,999')
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('===========================================================================');
    END view_least_visited_countries;

    PROCEDURE view_promotion_strategies(
        p_caller_id  IN users.user_id%TYPE,
        p_focus_area IN VARCHAR2 DEFAULT 'ALL'
    ) IS
        CURSOR c_strategies IS
            SELECT c.country_name,
                   c.tourism_tier,
                   ps.focus_area,
                   ps.recommended_action,
                   COUNT(a.attraction_id) AS registered_sites
              FROM promotion_strategies ps
              JOIN countries c ON ps.country_id = c.country_id
              LEFT JOIN attractions a ON c.country_id = a.country_id
             WHERE UPPER(p_focus_area) = 'ALL'
                OR UPPER(ps.focus_area) = UPPER(p_focus_area)
             GROUP BY c.country_name, c.tourism_tier, ps.focus_area, ps.recommended_action
             ORDER BY c.country_name ASC;
        v_count NUMBER := 0;
    BEGIN
        verify_user_access(p_caller_id, 'Analyst,Officer,Admin');

        DBMS_OUTPUT.PUT_LINE('===========================================================================');
        DBMS_OUTPUT.PUT_LINE('CULTURAL AND NATURAL TOURISM PROMOTION REPORT (Filter: ' || p_focus_area || ')');
        DBMS_OUTPUT.PUT_LINE('===========================================================================');

        FOR rec IN c_strategies LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(v_count || '. ' || UPPER(rec.country_name) ||
                                 ' [Tier: ' || NVL(rec.tourism_tier, 'Emerging') ||
                                 ' | Key Sites: ' || rec.registered_sites || ']');
            DBMS_OUTPUT.PUT_LINE('   Focus Area : ' || rec.focus_area);
            DBMS_OUTPUT.PUT_LINE('   Action Plan: ' || rec.recommended_action);
            DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------------');
        END LOOP;
    END view_promotion_strategies;

    PROCEDURE view_country_forecast(
        p_caller_id  IN users.user_id%TYPE,
        p_country_id IN countries.country_id%TYPE
    ) IS
        v_country_name countries.country_name%TYPE;
        CURSOR c_forecasts IS
            SELECT target_year,
                   moving_avg_pred,
                   regression_pred,
                   selected_model,
                   predicted_arrivals
              FROM tourism_forecasts
             WHERE country_id = p_country_id
             ORDER BY target_year ASC;
    BEGIN
        verify_user_access(p_caller_id, 'Analyst,Officer,Admin');

        BEGIN
            SELECT country_name INTO v_country_name
              FROM countries
             WHERE country_id = p_country_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20004, 'INVALID INPUT: Country ID ' || p_country_id || ' not found.');
        END;

        DBMS_OUTPUT.PUT_LINE('===========================================================================');
        DBMS_OUTPUT.PUT_LINE('TOURISM ARRIVAL FORECAST: ' || UPPER(v_country_name));
        DBMS_OUTPUT.PUT_LINE('===========================================================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Year', 8) || RPAD('Moving Avg', 16) || RPAD('Linear Regr', 16) || RPAD('Chosen Model', 16) || 'Final Forecast');
        DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------------');

        FOR rec IN c_forecasts LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.target_year, 8) ||
                RPAD(TO_CHAR(ROUND(rec.moving_avg_pred), '999,999,999'), 16) ||
                RPAD(TO_CHAR(ROUND(rec.regression_pred), '999,999,999'), 16) ||
                RPAD(rec.selected_model, 16) ||
                TO_CHAR(ROUND(rec.predicted_arrivals), '999,999,999')
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('===========================================================================');
    END view_country_forecast;

    PROCEDURE update_alert_threshold(
        p_caller_id    IN users.user_id%TYPE,
        p_new_arrivals IN alert_thresholds.min_annual_arrivals%TYPE,
        p_new_growth   IN alert_thresholds.min_growth_pct%TYPE
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Officer,Admin');

        IF p_new_arrivals <= 0 OR p_new_growth < 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'RULE VIOLATION: Arrivals must be > 0 and growth % >= 0.');
        END IF;

        UPDATE alert_thresholds
           SET min_annual_arrivals = p_new_arrivals,
               min_growth_pct      = p_new_growth,
               updated_by          = p_caller_id,
               updated_at          = SYSTIMESTAMP
         WHERE threshold_id = 1;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Thresholds updated by User ID ' || p_caller_id || '.');
    END update_alert_threshold;

    PROCEDURE view_rejected_records_report(
        p_caller_id IN users.user_id%TYPE,
        p_sample_n  IN NUMBER DEFAULT 5
    ) IS
        v_clean_cnt   NUMBER := 0;
        v_reject_cnt  NUMBER := 0;

        CURSOR c_reasons IS
            SELECT rejection_reason, COUNT(1) AS total_rejected

FROM rejected_records
GROUP BY rejection_reason
ORDER BY total_rejected DESC;
CURSOR c_samples IS
SELECT reject_id, rejection_reason
FROM rejected_records
ORDER BY reject_id DESC
FETCH FIRST p_sample_n ROWS ONLY;
BEGIN
verify_user_access(p_caller_id, 'Officer,Admin');
SELECT COUNT(1) INTO v_clean_cnt  FROM tourism_stats;
SELECT COUNT(1) INTO v_reject_cnt FROM rejected_records;
DBMS_OUTPUT.PUT_LINE('===========================================================================');
DBMS_OUTPUT.PUT_LINE('DATA QUALITY AND REJECTED ROWS REPORT');
DBMS_OUTPUT.PUT_LINE('===========================================================================');
DBMS_OUTPUT.PUT_LINE('Clean Production Rows Loaded : ' || TO_CHAR(v_clean_cnt, '999,999'));
DBMS_OUTPUT.PUT_LINE('Quarantined Rejected Rows    : ' || TO_CHAR(v_reject_cnt, '999,999'));
DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('BREAKDOWN BY REJECTION REASON:');
FOR r IN c_reasons LOOP
DBMS_OUTPUT.PUT_LINE('  - ' || RPAD(r.rejection_reason, 45) || ': ' || TO_CHAR(r.total_rejected, '999,999'));
END LOOP;
DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('RECENT REJECTED SAMPLES (Top ' || p_sample_n || '):');
FOR s IN c_samples LOOP
DBMS_OUTPUT.PUT_LINE('  [#' || s.reject_id || '] ' || s.rejection_reason);
END LOOP;
DBMS_OUTPUT.PUT_LINE('===========================================================================');
END view_rejected_records_report;
PROCEDURE toggle_user_status(
p_caller_id   IN users.user_id%TYPE,
p_target_user IN users.user_id%TYPE,
p_new_status  IN users.is_active%TYPE
) IS
BEGIN
verify_user_access(p_caller_id, 'Admin');
IF UPPER(p_new_status) NOT IN ('Y', 'N') THEN
RAISE_APPLICATION_ERROR(-20004, 'RULE VIOLATION: Status must be Y or N.');
END IF;
UPDATE users
SET is_active = UPPER(p_new_status)
WHERE user_id = p_target_user;
IF SQL%ROWCOUNT = 0 THEN
RAISE_APPLICATION_ERROR(-20001, 'TARGET ERROR: Target User ID ' || p_target_user || ' not found.');
END IF;
COMMIT;
DBMS_OUTPUT.PUT_LINE('SUCCESS: User ID ' || p_target_user || ' status set to [' || UPPER(p_new_status) || '].');
END toggle_user_status;
PROCEDURE view_audit_log(
p_caller_id IN users.user_id%TYPE,
p_limit     IN NUMBER DEFAULT 15
) IS
CURSOR c_audit IS
SELECT audit_id,
table_name,
action_type,
changed_by,
TO_CHAR(change_timestamp, 'YYYY-MM-DD HH24:MI:SS') AS log_time
FROM audit_log
ORDER BY audit_id DESC
FETCH FIRST p_limit ROWS ONLY;
BEGIN
verify_user_access(p_caller_id, 'Admin');
DBMS_OUTPUT.PUT_LINE('===========================================================================');
DBMS_OUTPUT.PUT_LINE('SYSTEM AUDIT TRAIL (Latest ' || p_limit || ' Events)');
DBMS_OUTPUT.PUT_LINE('===========================================================================');
DBMS_OUTPUT.PUT_LINE(RPAD('ID', 6) || RPAD('Timestamp', 21) || RPAD('Table', 18) || RPAD('Action', 10) || 'User');
DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------------');
FOR rec IN c_audit LOOP
DBMS_OUTPUT.PUT_LINE(
RPAD(rec.audit_id, 6) ||
RPAD(rec.log_time, 21) ||
RPAD(rec.table_name, 18) ||
RPAD(rec.action_type, 10) ||
NVL(rec.changed_by, 'SYSTEM')
);
END LOOP;
DBMS_OUTPUT.PUT_LINE('===========================================================================');
END view_audit_log;

PROCEDURE generate_tourism_forecasts(
        p_caller_id   IN users.user_id%TYPE,
        p_target_year IN NUMBER DEFAULT 2025
    ) IS
        v_min_growth NUMBER;
        v_mov_avg    NUMBER;
        v_regr       NUMBER;
        v_err_mov    NUMBER;
        v_err_regr   NUMBER;
        v_chosen     VARCHAR2(30);
        v_final      NUMBER;
        v_growth     NUMBER;
    BEGIN
        -- Enforce Role-Based Security (Only Officer or Admin can regenerate forecasts)
        verify_user_access(p_caller_id, 'Officer,Admin');

        SELECT min_growth_pct INTO v_min_growth FROM alert_thresholds WHERE threshold_id = 1;

        DELETE FROM tourism_forecasts WHERE target_year = p_target_year;

        FOR rec IN (
            SELECT c.country_id,
                   AVG(CASE WHEN ts.record_year >= (SELECT MAX(record_year) - 2 FROM tourism_stats)
                            THEN ts.tourist_arrivals END) AS mov_avg_pred,
                   (REGR_SLOPE(ts.tourist_arrivals, ts.record_year) * p_target_year +
                    REGR_INTERCEPT(ts.tourist_arrivals, ts.record_year)) AS regr_pred,
                   MAX(CASE WHEN ts.record_year = (SELECT MAX(record_year) FROM tourism_stats)
                            THEN ts.tourist_arrivals END) AS latest_actual
              FROM countries c
              JOIN tourism_stats ts ON c.country_id = ts.country_id
             GROUP BY c.country_id
            HAVING COUNT(ts.tourist_arrivals) >= 5
        ) LOOP
            v_mov_avg  := GREATEST(NVL(rec.mov_avg_pred, 0), 0);
            v_regr     := GREATEST(NVL(rec.regr_pred, 0), 0);
            v_err_mov  := ABS(v_mov_avg - NVL(rec.latest_actual, 0));
            v_err_regr := ABS(v_regr - NVL(rec.latest_actual, 0));

            IF v_err_regr <= v_err_mov THEN
                v_chosen := 'Oracle Linear Regression';
                v_final  := ROUND(v_regr);
            ELSE
                v_chosen := '3-Year Moving Average';
                v_final  := ROUND(v_mov_avg);
            END IF;

            INSERT INTO tourism_forecasts (
                forecast_id, country_id, target_year, moving_avg_pred,
                regression_pred, selected_model, predicted_arrivals
            ) VALUES (
                (SELECT NVL(MAX(forecast_id), 0) + 1 FROM tourism_forecasts),
                rec.country_id, p_target_year, ROUND(v_mov_avg),
                ROUND(v_regr), v_chosen, v_final
            );

            IF NVL(rec.latest_actual, 0) > 0 THEN
                v_growth := ((v_final - rec.latest_actual) / rec.latest_actual) * 100;
                IF v_growth < v_min_growth THEN
                    INSERT INTO country_alerts (
                        alert_id, country_id, alert_type, alert_message, created_at, status
                    ) VALUES (
                        (SELECT NVL(MAX(alert_id), 0) + 1 FROM country_alerts),
                        rec.country_id,
                        'Stagnant Growth',
                        'Projected growth (' || ROUND(v_growth, 2) || '%) is below threshold (' || v_min_growth || '%).',
                        SYSTIMESTAMP,
                        'Open'
                    );
                END IF;
            END IF;
        END LOOP;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Forecasts and stagnation alerts generated for year ' || p_target_year || '.');
    END generate_tourism_forecasts;

END afritour_core_pkg;
/


-- 1. View: Country Tourism Rankings & Cultural/Natural Asset Summary
CREATE OR REPLACE VIEW vw_ai_country_summary AS
SELECT c.country_name,
       r.region_name,
       c.tourism_tier,
       NVL(c.dominant_asset_type, 'Balanced') AS dominant_asset_type,
       ROUND(AVG(ts.tourist_arrivals))        AS avg_annual_arrivals,
       ROUND(AVG(ts.tourism_receipts_usd))    AS avg_annual_receipts_usd,
       COUNT(DISTINCT a.attraction_id)        AS registered_attractions,
       SUM(CASE WHEN a.is_unesco = 'Y' THEN 1 ELSE 0 END) AS unesco_sites
  FROM countries c
  JOIN regions r ON c.region_id = r.region_id
  LEFT JOIN tourism_stats ts ON c.country_id = ts.country_id
  LEFT JOIN attractions a ON c.country_id = a.country_id
 GROUP BY c.country_name, r.region_name, c.tourism_tier, c.dominant_asset_type;

-- 2. View: Active Alerts & Cultural/Natural Promotion Strategies
CREATE OR REPLACE VIEW vw_ai_promotion_plans AS
SELECT c.country_name,
       r.region_name,
       ca.alert_type,
       ca.status AS alert_status,
       ps.focus_area,
       ps.recommended_action
  FROM promotion_strategies ps
  JOIN countries c ON ps.country_id = c.country_id
  JOIN regions r ON c.region_id = r.region_id
  LEFT JOIN country_alerts ca ON ps.alert_id = ca.alert_id;

-- 3. View: Tourism Arrival Predictions & Model Selection
CREATE OR REPLACE VIEW vw_ai_forecasts AS
SELECT c.country_name,
       r.region_name,
       tf.target_year,
       ROUND(tf.moving_avg_pred)    AS moving_avg_forecast,
       ROUND(tf.regression_pred)    AS linear_regression_forecast,
       tf.selected_model,
       ROUND(tf.predicted_arrivals) AS final_predicted_arrivals
  FROM tourism_forecasts tf
  JOIN countries c ON tf.country_id = c.country_id
  JOIN regions r ON c.region_id = r.region_id;


