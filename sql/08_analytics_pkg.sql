SET DEFINE OFF
-- =====================================================================
-- File    : 08_analytics_pkg.sql
-- Purpose : Answers to the 5 questions (formatted reports) and the
--           PREDICTION of next-season production by district and crop.
--
-- Prediction: two methods are compared for every district x crop x season
--   M1 MOVING_AVG   = average of the last 3 years
--   M2 LINEAR_TREND = least-squares line through all years (REGR_SLOPE/INTERCEPT)
--   Backtest: each method predicts the latest known year (2025) using only
--   the years before it; the absolute % error decides which method is used.
--   Use in the system: when the chosen forecast is > 15% below the last
--   actual production, a FORECAST_DROP alert warns the agricultural officer.
-- =====================================================================
CREATE OR REPLACE PACKAGE agri_analytics_pkg AS
    e_no_data EXCEPTION;  PRAGMA EXCEPTION_INIT(e_no_data, -20040);

    c_drop_warning_pct CONSTANT NUMBER := 15;   -- forecast drop that triggers a warning

    -- the 5 questions
    PROCEDURE q1_top_crops(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_district IN VARCHAR2 DEFAULT NULL);
    PROCEDURE q2_loss_rates(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025);
    PROCEDURE q3_fertilizer_vs_yield(p_user_id IN NUMBER);
    PROCEDURE q4_sold_stored_lost(p_user_id IN NUMBER);
    PROCEDURE q5_lowest_yields(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_crop IN VARCHAR2 DEFAULT NULL);

    -- prediction
    PROCEDURE run_forecasts(p_user_id IN NUMBER, p_season IN VARCHAR2 DEFAULT 'A', p_target_year IN NUMBER DEFAULT 2026);
    PROCEDURE print_forecast(p_user_id IN NUMBER, p_district IN VARCHAR2, p_crop IN VARCHAR2, p_season IN VARCHAR2 DEFAULT 'A');
    PROCEDURE print_forecast_accuracy(p_user_id IN NUMBER);

    -- other reports
    PROCEDURE show_alerts(p_user_id IN NUMBER, p_status IN VARCHAR2 DEFAULT 'OPEN', p_max_rows IN NUMBER DEFAULT 15,
                          p_type IN VARCHAR2 DEFAULT NULL);
    PROCEDURE show_audit(p_user_id IN NUMBER, p_max_rows IN NUMBER DEFAULT 20);
    PROCEDURE show_recorded_production(p_user_id IN NUMBER);

    FUNCTION fmt(p_num IN NUMBER, p_width IN PLS_INTEGER DEFAULT 12) RETURN VARCHAR2;
END agri_analytics_pkg;
/

CREATE OR REPLACE PACKAGE BODY agri_analytics_pkg AS

    FUNCTION fmt(p_num IN NUMBER, p_width IN PLS_INTEGER DEFAULT 12) RETURN VARCHAR2 IS
    BEGIN
        RETURN LPAD(NVL(TRIM(TO_CHAR(p_num, '999,999,990.0')), '-'), p_width);
    END fmt;

    PROCEDURE line(p_char IN VARCHAR2 DEFAULT '-') IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_char, 88, p_char));
    END line;

    PROCEDURE title(p_text IN VARCHAR2) IS
    BEGIN
        line('=');
        DBMS_OUTPUT.PUT_LINE(' ' || p_text);
        line('=');
    END title;

    -- ------------------------------------------------------------------ Q1
    PROCEDURE q1_top_crops(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_district IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_top IS
            SELECT district_name, crop_rank, crop_name, annual_production_mt
              FROM v_q1_top_crops_by_district
             WHERE survey_year = p_year
               AND crop_rank <= 3
               AND (p_district IS NULL OR UPPER(district_name) = UPPER(TRIM(p_district)))
             ORDER BY district_name, crop_rank;
        v_found BOOLEAN := FALSE;
        v_prev  VARCHAR2(50) := '#';
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        title('Q1. TOP 3 CROPS BY PRODUCTION IN EACH DISTRICT - ' || p_year || ' (Seasons A+B+C, MT)');
        DBMS_OUTPUT.PUT_LINE(RPAD('DISTRICT', 14) || RPAD('#', 3) || RPAD('CROP', 20) || LPAD('PRODUCTION MT', 16));
        line;
        FOR r IN c_top LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN r.district_name <> v_prev THEN r.district_name ELSE ' ' END, 14) ||
                                 RPAD(r.crop_rank, 3) || RPAD(r.crop_name, 20) || fmt(r.annual_production_mt, 16));
            v_prev := r.district_name;
        END LOOP;
        IF NOT v_found THEN
            RAISE_APPLICATION_ERROR(-20040, 'No production data for year ' || p_year ||
                                    CASE WHEN p_district IS NOT NULL THEN ' and district ' || p_district END || '.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('Source: NISR Seasonal Agricultural Survey ' || p_year || ' (view V_Q1_TOP_CROPS_BY_DISTRICT)');
    END q1_top_crops;

    -- ------------------------------------------------------------------ Q2
    PROCEDURE q2_loss_rates(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025) IS
        CURSOR c_dist IS
            SELECT loss_rank, district_name, production_mt, est_loss_mt, est_loss_rate_pct
              FROM v_q2_district_loss_rates WHERE survey_year = p_year AND loss_rank <= 10 ORDER BY loss_rank;
        CURSOR c_crop IS
            SELECT crop_name, ROUND(AVG(loss_pct), 2) loss_pct
              FROM v_q2_loss_by_crop WHERE survey_year = p_year AND loss_pct IS NOT NULL
             GROUP BY crop_name ORDER BY 2 DESC FETCH FIRST 5 ROWS ONLY;
        v_found BOOLEAN := FALSE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        title('Q2. DISTRICTS WITH THE HIGHEST POST-HARVEST LOSS RATES - ' || p_year);
        DBMS_OUTPUT.PUT_LINE(RPAD('#', 4) || RPAD('DISTRICT', 14) || LPAD('PRODUCTION MT', 16) || LPAD('EST. LOSS MT', 14) || LPAD('LOSS %', 9));
        line;
        FOR r IN c_dist LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.loss_rank, 4) || RPAD(r.district_name, 14) || fmt(r.production_mt, 16) ||
                                 fmt(r.est_loss_mt, 14) || LPAD(TO_CHAR(r.est_loss_rate_pct, '990.00'), 9));
        END LOOP;
        IF NOT v_found THEN
            RAISE_APPLICATION_ERROR(-20040, 'No loss data for year ' || p_year || '.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Crops with the highest NISR post-harvest loss % in ' || p_year || ':');
        FOR r IN c_crop LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.crop_name, 20) || LPAD(TO_CHAR(r.loss_pct, '990.00'), 8) || ' %');
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Method: district production of each crop x NISR loss % of that crop and season.');
    END q2_loss_rates;

    -- ------------------------------------------------------------------ Q3
    PROCEDURE q3_fertilizer_vs_yield(p_user_id IN NUMBER) IS
        CURSOR c_corr IS
            SELECT crop_name, season_code, observations, corr_inorganic_yield, avg_yield_high_fert, avg_yield_low_fert
              FROM v_q3_fert_yield_correlation
             WHERE crop_name IN ('Maize','Irish potato','Paddy rice','Wheat','Bush bean','Climbing bean','Sorghum','Soybean')
             ORDER BY corr_inorganic_yield DESC NULLS LAST;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        title('Q3. FERTILISER USE vs YIELD PER HECTARE (districts, 2021-2025)');
        DBMS_OUTPUT.PUT_LINE(RPAD('CROP', 16) || RPAD('SEASON', 7) || LPAD('N', 5) || LPAD('CORRELATION', 13) ||
                             LPAD('YIELD >=50%', 13) || LPAD('YIELD <20%', 12));
        DBMS_OUTPUT.PUT_LINE(RPAD(' ', 41) || LPAD('fert users', 13) || LPAD('fert users', 12));
        line;
        FOR r IN c_corr LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.crop_name, 16) || RPAD(r.season_code, 7) || LPAD(r.observations, 5) ||
                                 LPAD(TO_CHAR(r.corr_inorganic_yield, '0.000'), 13) ||
                                 fmt(r.avg_yield_high_fert, 13) || fmt(r.avg_yield_low_fert, 12));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Correlation = Pearson r between % of farmers using inorganic fertilizer and yield (kg/ha).');
    END q3_fertilizer_vs_yield;

    -- ------------------------------------------------------------------ Q4
    PROCEDURE q4_sold_stored_lost(p_user_id IN NUMBER) IS
        CURSOR c_sum IS SELECT * FROM v_q4_use_summary ORDER BY survey_year;
        v_sim_sold NUMBER; v_sim_stored NUMBER; v_sim_lost NUMBER;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        title('Q4. QUANTITIES SOLD, STORED AND LOST (NISR, national, MT)');
        DBMS_OUTPUT.PUT_LINE(RPAD('YEAR', 6) || LPAD('PRODUCTION', 13) || LPAD('SOLD', 12) || LPAD('STORED', 10) ||
                             LPAD('LOST', 10) || LPAD('SOLD%', 7) || LPAD('STORED%', 9) || LPAD('LOST%', 7));
        line;
        FOR r IN c_sum LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.survey_year, 6) || fmt(r.production_mt, 13) || fmt(r.sold_mt, 12) ||
                                 fmt(r.stored_mt, 10) || fmt(r.lost_mt, 10) || LPAD(r.sold_share_pct, 7) ||
                                 LPAD(r.stored_share_pct, 9) || LPAD(r.lost_share_pct, 7));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Note: 2021-2022 workbooks publish use-of-production for Season C only.');

        SELECT NVL(SUM(sold_kg), 0), NVL(SUM(stored_kg), 0), NVL(SUM(lost_kg), 0)
          INTO v_sim_sold, v_sim_stored, v_sim_lost FROM v_recorded_production;
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Recorded in this system (SIMULATED_DEMO farmer records): sold ' || v_sim_sold ||
                             ' kg, stored ' || v_sim_stored || ' kg, lost ' || v_sim_lost || ' kg.');
    END q4_sold_stored_lost;

    -- ------------------------------------------------------------------ Q5
    PROCEDURE q5_lowest_yields(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_crop IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_idx IS
            SELECT lowest_rank, district_name, province_name, crops_compared, avg_yield_index
              FROM v_q5_district_yield_index WHERE survey_year = p_year AND lowest_rank <= 10 ORDER BY lowest_rank;
        CURSOR c_crop IS
            SELECT season_code, district_name, yield_kg_ha, national_yield_kg_ha, yield_index
              FROM v_q5_lowest_yields
             WHERE survey_year = p_year AND UPPER(crop_name) = UPPER(p_crop) AND low_rank <= 5
             ORDER BY season_code, low_rank;
        v_found BOOLEAN := FALSE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        IF p_crop IS NULL THEN
            title('Q5. DISTRICTS WITH THE LOWEST YIELDS - ' || p_year || ' (100 = national average)');
            DBMS_OUTPUT.PUT_LINE(RPAD('#', 4) || RPAD('DISTRICT', 14) || RPAD('PROVINCE', 20) || LPAD('CROPS', 7) || LPAD('YIELD INDEX', 13));
            line;
            FOR r IN c_idx LOOP
                v_found := TRUE;
                DBMS_OUTPUT.PUT_LINE(RPAD(r.lowest_rank, 4) || RPAD(r.district_name, 14) || RPAD(r.province_name, 20) ||
                                     LPAD(r.crops_compared, 7) || LPAD(TO_CHAR(r.avg_yield_index, '990.0'), 13));
            END LOOP;
        ELSE
            title('Q5. LOWEST ' || UPPER(p_crop) || ' YIELDS BY DISTRICT - ' || p_year);
            DBMS_OUTPUT.PUT_LINE(RPAD('SEASON', 8) || RPAD('DISTRICT', 14) || LPAD('YIELD KG/HA', 13) || LPAD('NATIONAL', 12) || LPAD('INDEX', 8));
            line;
            FOR r IN c_crop LOOP
                v_found := TRUE;
                DBMS_OUTPUT.PUT_LINE(RPAD(r.season_code, 8) || RPAD(r.district_name, 14) || fmt(r.yield_kg_ha, 13) ||
                                     fmt(r.national_yield_kg_ha, 12) || LPAD(TO_CHAR(r.yield_index, '990.0'), 8));
            END LOOP;
        END IF;
        IF NOT v_found THEN
            RAISE_APPLICATION_ERROR(-20040, 'No yield data for year ' || p_year ||
                                    CASE WHEN p_crop IS NOT NULL THEN ' and crop ' || p_crop END || '.');
        END IF;
    END q5_lowest_yields;

    -- ------------------------------------------------------------------ PREDICTION
    PROCEDURE run_forecasts(p_user_id IN NUMBER, p_season IN VARCHAR2 DEFAULT 'A', p_target_year IN NUMBER DEFAULT 2026) IS
        -- one row per district x crop with everything both methods need
        CURSOR c_series IS
            WITH h AS (
                SELECT n.district_id, n.crop_id, s.survey_year y, n.production_mt v
                  FROM nisr_crop_stats n JOIN seasons s ON s.season_id = n.season_id
                 WHERE s.season_code = UPPER(p_season) AND n.production_mt IS NOT NULL
                   AND s.survey_year < p_target_year),
            m AS (SELECT district_id, crop_id, MAX(y) last_y FROM h GROUP BY district_id, crop_id)
            SELECT h.district_id, h.crop_id, m.last_y,
                   COUNT(*)                                                     AS n_years,
                   MAX(CASE WHEN h.y = m.last_y THEN h.v END)                   AS last_actual,
                   -- forecasts for the target year (all history)
                   AVG(CASE WHEN h.y > m.last_y - 3 THEN h.v END)               AS ma_fc,
                   REGR_SLOPE(h.v, h.y) * p_target_year + REGR_INTERCEPT(h.v, h.y) AS lt_fc,
                   -- backtest: predict last_y using only years before it
                   AVG(CASE WHEN h.y < m.last_y AND h.y >= m.last_y - 3 THEN h.v END) AS ma_bt,
                   REGR_SLOPE(CASE WHEN h.y < m.last_y THEN h.v END, CASE WHEN h.y < m.last_y THEN h.y END) * m.last_y
                 + REGR_INTERCEPT(CASE WHEN h.y < m.last_y THEN h.v END, CASE WHEN h.y < m.last_y THEN h.y END) AS lt_bt
              FROM h JOIN m ON m.district_id = h.district_id AND m.crop_id = h.crop_id
             GROUP BY h.district_id, h.crop_id, m.last_y
            HAVING COUNT(*) >= 4 AND MAX(CASE WHEN h.y = m.last_y THEN h.v END) > 0;

        TYPE t_series IS TABLE OF c_series%ROWTYPE;
        v_s t_series;

        TYPE t_num IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
        TYPE t_vc  IS TABLE OF VARCHAR2(12) INDEX BY PLS_INTEGER;
        a_ma_err t_num; a_lt_err t_num; a_choice t_vc; a_fc t_num; a_lt t_num;
        v_warn NUMBER := 0;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'RUN_FORECAST');
        IF UPPER(p_season) NOT IN ('A','B','C') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Season must be A, B or C.');
        END IF;

        OPEN c_series;
        FETCH c_series BULK COLLECT INTO v_s;
        CLOSE c_series;
        IF v_s.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20040, 'Not enough history (4+ years) to forecast Season ' || p_season || '.');
        END IF;

        FOR i IN 1 .. v_s.COUNT LOOP
            a_lt(i)     := GREATEST(v_s(i).lt_fc, 0);                -- production cannot be negative
            a_ma_err(i) := ROUND(ABS(v_s(i).ma_bt - v_s(i).last_actual) / v_s(i).last_actual * 100, 2);
            a_lt_err(i) := ROUND(ABS(GREATEST(v_s(i).lt_bt, 0) - v_s(i).last_actual) / v_s(i).last_actual * 100, 2);
            IF NVL(a_lt_err(i), 1e9) < NVL(a_ma_err(i), 1e9) THEN
                a_choice(i) := 'LINEAR_TREND'; a_fc(i) := a_lt(i);
            ELSE
                a_choice(i) := 'MOVING_AVG';   a_fc(i) := v_s(i).ma_fc;
            END IF;
        END LOOP;

        FORALL i IN 1 .. v_s.COUNT
            MERGE INTO production_forecasts t
            USING (SELECT v_s(i).district_id district_id, v_s(i).crop_id crop_id FROM dual) s
               ON (t.district_id = s.district_id AND t.crop_id = s.crop_id
                   AND t.season_code = UPPER(p_season) AND t.target_year = p_target_year)
             WHEN MATCHED THEN UPDATE SET
                  t.last_actual_mt = v_s(i).last_actual, t.ma_forecast_mt = v_s(i).ma_fc, t.lt_forecast_mt = a_lt(i),
                  t.ma_backtest_err_pct = a_ma_err(i), t.lt_backtest_err_pct = a_lt_err(i),
                  t.chosen_method = a_choice(i), t.chosen_forecast_mt = a_fc(i),
                  t.created_by = p_user_id, t.created_at = SYSDATE
             WHEN NOT MATCHED THEN INSERT
                  (district_id, crop_id, season_code, target_year, last_actual_mt, ma_forecast_mt, lt_forecast_mt,
                   ma_backtest_err_pct, lt_backtest_err_pct, chosen_method, chosen_forecast_mt, created_by)
                  VALUES (v_s(i).district_id, v_s(i).crop_id, UPPER(p_season), p_target_year, v_s(i).last_actual,
                          v_s(i).ma_fc, a_lt(i), a_ma_err(i), a_lt_err(i), a_choice(i), a_fc(i), p_user_id);

        -- use the prediction: warn when production is expected to drop sharply
        INSERT INTO alerts (alert_type, severity, district_id, crop_id, season_id, metric_value, message)
        SELECT 'FORECAST_DROP',
               CASE WHEN chg <= -30 THEN 'HIGH' ELSE 'MEDIUM' END,
               f.district_id, f.crop_id, s.season_id, chg,
               d.district_name || ': ' || c.crop_name || ' Season ' || f.season_code || ' ' || f.target_year ||
               ' forecast ' || ROUND(f.chosen_forecast_mt) || ' MT (' || f.chosen_method || ') is ' || ABS(chg) ||
               '% below ' || (f.target_year - 1) || ' (' || ROUND(f.last_actual_mt) || ' MT). Plan inputs / food security.'
          FROM (SELECT pf.*, ROUND((pf.chosen_forecast_mt - pf.last_actual_mt) / pf.last_actual_mt * 100, 1) chg
                  FROM production_forecasts pf
                 WHERE pf.season_code = UPPER(p_season) AND pf.target_year = p_target_year) f
          JOIN districts d ON d.district_id = f.district_id
          JOIN crops c     ON c.crop_id = f.crop_id
          JOIN seasons s   ON s.survey_year = f.target_year AND s.season_code = f.season_code
         WHERE f.chg <= -c_drop_warning_pct
           AND f.last_actual_mt >= 1000                       -- only crops that matter for the district
           AND NOT EXISTS (SELECT 1 FROM alerts a WHERE a.alert_type = 'FORECAST_DROP'
                              AND a.district_id = f.district_id AND a.crop_id = f.crop_id AND a.season_id = s.season_id);
        v_warn := SQL%ROWCOUNT;

        agri_security_pkg.log_event(p_user_id, 'PRODUCTION_FORECASTS', NULL, 'RUN_FORECAST',
            'Season ' || p_season || ' ' || p_target_year || ': ' || v_s.COUNT || ' forecasts, ' || v_warn || ' warnings');
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('[OK] ' || v_s.COUNT || ' forecasts for Season ' || UPPER(p_season) || ' ' || p_target_year ||
                             ' saved; ' || v_warn || ' FORECAST_DROP warnings created.');
    END run_forecasts;

    PROCEDURE print_forecast(p_user_id IN NUMBER, p_district IN VARCHAR2, p_crop IN VARCHAR2, p_season IN VARCHAR2 DEFAULT 'A') IS
        CURSOR c_hist IS
            SELECT survey_year, production_mt, harvested_area_ha, yield_kg_ha
              FROM v_crop_stats
             WHERE UPPER(district_name) = UPPER(TRIM(p_district)) AND UPPER(crop_name) = UPPER(TRIM(p_crop))
               AND season_code = UPPER(p_season)
             ORDER BY survey_year;
        v_fc v_forecasts%ROWTYPE;
        v_found BOOLEAN := FALSE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        title('PREDICTION: ' || INITCAP(p_crop) || ' in ' || INITCAP(p_district) || ', Season ' || UPPER(p_season));
        DBMS_OUTPUT.PUT_LINE(RPAD('YEAR', 8) || LPAD('PRODUCTION MT', 16) || LPAD('AREA HA', 12) || LPAD('YIELD KG/HA', 14));
        line;
        FOR r IN c_hist LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.survey_year, 8) || fmt(r.production_mt, 16) || fmt(r.harvested_area_ha, 12) || fmt(r.yield_kg_ha, 14));
        END LOOP;
        IF NOT v_found THEN
            RAISE_APPLICATION_ERROR(-20040, 'No history for ' || p_crop || ' in ' || p_district || ' (Season ' || p_season || ').');
        END IF;
        BEGIN
            SELECT * INTO v_fc FROM v_forecasts
             WHERE UPPER(district_name) = UPPER(TRIM(p_district)) AND UPPER(crop_name) = UPPER(TRIM(p_crop))
               AND season_code = UPPER(p_season)
               AND target_year = (SELECT MAX(target_year) FROM production_forecasts);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('No forecast yet - run agri_analytics_pkg.run_forecasts first.');
                RETURN;
        END;
        line;
        DBMS_OUTPUT.PUT_LINE('Forecast for ' || v_fc.target_year || ':');
        DBMS_OUTPUT.PUT_LINE('  M1 3-year moving average : ' || fmt(v_fc.moving_avg_forecast_mt) || ' MT   backtest error ' || v_fc.ma_backtest_err_pct || '%');
        DBMS_OUTPUT.PUT_LINE('  M2 linear trend          : ' || fmt(v_fc.linear_trend_forecast_mt) || ' MT   backtest error ' || v_fc.lt_backtest_err_pct || '%');
        DBMS_OUTPUT.PUT_LINE('  Chosen (lower error)     : ' || v_fc.chosen_method || ' -> ' || TRIM(fmt(v_fc.chosen_forecast_mt)) ||
                             ' MT (' || CASE WHEN v_fc.change_pct >= 0 THEN '+' END || v_fc.change_pct || '% vs ' || (v_fc.target_year - 1) || ')');
        IF v_fc.change_pct <= -c_drop_warning_pct THEN
            DBMS_OUTPUT.PUT_LINE('  WARNING: expected drop of more than ' || c_drop_warning_pct || '% - see FORECAST_DROP alerts.');
        END IF;
    END print_forecast;

    PROCEDURE print_forecast_accuracy(p_user_id IN NUMBER) IS
        CURSOR c_acc IS
            SELECT season_code, COUNT(*) n,
                   ROUND(AVG(LEAST(ma_backtest_err_pct, 500)), 1) ma_mape,
                   ROUND(AVG(LEAST(lt_backtest_err_pct, 500)), 1) lt_mape,
                   ROUND(MEDIAN(ma_backtest_err_pct), 1) ma_med,
                   ROUND(MEDIAN(lt_backtest_err_pct), 1) lt_med,
                   SUM(CASE WHEN chosen_method = 'MOVING_AVG' THEN 1 ELSE 0 END) ma_wins,
                   SUM(CASE WHEN chosen_method = 'LINEAR_TREND' THEN 1 ELSE 0 END) lt_wins
              FROM production_forecasts
             GROUP BY season_code ORDER BY season_code;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        title('PREDICTION ACCURACY: MOVING AVERAGE vs LINEAR TREND (backtest on latest year)');
        DBMS_OUTPUT.PUT_LINE(RPAD('SEASON', 8) || LPAD('SERIES', 8) || LPAD('MA MAPE%', 10) || LPAD('LT MAPE%', 10) ||
                             LPAD('MA MEDIAN%', 12) || LPAD('LT MEDIAN%', 12) || LPAD('MA WINS', 9) || LPAD('LT WINS', 9));
        line;
        FOR r IN c_acc LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.season_code, 8) || LPAD(r.n, 8) || LPAD(r.ma_mape, 10) || LPAD(r.lt_mape, 10) ||
                                 LPAD(r.ma_med, 12) || LPAD(r.lt_med, 12) || LPAD(r.ma_wins, 9) || LPAD(r.lt_wins, 9));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('MAPE = mean absolute % error (capped at 500% per series). Lower is better.');
    END print_forecast_accuracy;

    -- ------------------------------------------------------------------ other reports
    PROCEDURE show_alerts(p_user_id IN NUMBER, p_status IN VARCHAR2 DEFAULT 'OPEN', p_max_rows IN NUMBER DEFAULT 15,
                          p_type IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_al IS
            SELECT alert_id, alert_type, severity, alert_status, message
              FROM v_alerts
             WHERE alert_status = UPPER(p_status)
               AND (p_type IS NULL OR alert_type = UPPER(p_type))
             -- farm-level loss alerts first (they need a visit), then by severity
             ORDER BY CASE alert_type WHEN 'LOSS_RATE' THEN 0 ELSE 1 END,
                      CASE severity WHEN 'HIGH' THEN 1 WHEN 'MEDIUM' THEN 2 ELSE 3 END, alert_id DESC
             FETCH FIRST p_max_rows ROWS ONLY;
        v_total NUMBER;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'REVIEW_ALERT');
        SELECT COUNT(*) INTO v_total FROM alerts
         WHERE alert_status = UPPER(p_status) AND (p_type IS NULL OR alert_type = UPPER(p_type));
        title(UPPER(p_status) || ' ' || UPPER(p_type) || ' ALERTS (' || v_total || ' in total, showing up to ' || p_max_rows || ')');
        FOR r IN c_al LOOP
            DBMS_OUTPUT.PUT_LINE('#' || RPAD(r.alert_id, 5) || RPAD(r.alert_type, 14) || RPAD(r.severity, 7) || SUBSTR(r.message, 1, 120));
        END LOOP;
    END show_alerts;

    PROCEDURE show_audit(p_user_id IN NUMBER, p_max_rows IN NUMBER DEFAULT 20) IS
        CURSOR c_au IS
            SELECT a.logged_at, NVL(u.username, '(' || a.db_user || ')') who, a.table_name, a.record_id,
                   a.action_type, a.old_values, a.new_values
              FROM audit_log a LEFT JOIN system_users u ON u.user_id = a.performed_by
             ORDER BY a.audit_id DESC FETCH FIRST p_max_rows ROWS ONLY;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_AUDIT');
        title('HISTORY: LAST ' || p_max_rows || ' CHANGES (who / what / when)');
        FOR r IN c_au LOOP
            DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.logged_at, 'DD-Mon HH24:MI:SS') || ' ' || RPAD(r.who, 14) || RPAD(r.action_type, 20) ||
                                 r.table_name || '#' || r.record_id);
            IF r.old_values IS NOT NULL THEN DBMS_OUTPUT.PUT_LINE(RPAD(' ', 16) || 'old: ' || SUBSTR(r.old_values, 1, 100)); END IF;
            IF r.new_values IS NOT NULL THEN DBMS_OUTPUT.PUT_LINE(RPAD(' ', 16) || 'new: ' || SUBSTR(r.new_values, 1, 100)); END IF;
        END LOOP;
    END show_audit;

    PROCEDURE show_recorded_production(p_user_id IN NUMBER) IS
        CURSOR c_rp IS SELECT * FROM v_recorded_production ORDER BY production_id;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VIEW_REPORTS');
        title('PRODUCTION RECORDS ENTERED IN THE SYSTEM (data_source = SIMULATED_DEMO)');
        DBMS_OUTPUT.PUT_LINE(RPAD('ID', 4) || RPAD('FARMER', 18) || RPAD('DISTRICT', 11) || RPAD('CROP', 14) ||
                             LPAD('HARVEST', 9) || LPAD('SOLD', 8) || LPAD('STORED', 8) || LPAD('LOST', 7) || LPAD('LOSS%', 7) || '  STATUS');
        line;
        FOR r IN c_rp LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.production_id, 4) || RPAD(SUBSTR(r.farmer, 1, 17), 18) || RPAD(r.district_name, 11) ||
                                 RPAD(r.crop_name, 14) || LPAD(r.harvest_qty_kg, 9) || LPAD(r.sold_kg, 8) || LPAD(r.stored_kg, 8) ||
                                 LPAD(r.lost_kg, 7) || LPAD(r.loss_rate_pct, 7) || '  ' || r.production_status);
        END LOOP;
    END show_recorded_production;

END agri_analytics_pkg;
/
SHOW ERRORS
PROMPT === 08_analytics_pkg.sql completed ===
