-- =============================================================================
-- INSY 8311: Database Development with PL/SQL (2026-2027/1)
-- Student  : MUHIRE Daddy (ID: 29637)
-- File     : 06_analytics_views.sql
-- Purpose  : Analytical and "Ask Your System" restricted views answering all 5+
--            proposal questions, daily >40% spike detection, EOM forecasting,
--            and ETL/budget KPIs.
-- =============================================================================

-- Q1: Hours of the day and customer behavior groups with highest avg kWh
CREATE OR REPLACE VIEW VW_Q1_HOURLY_BEHAVIOR_PEAKS AS
SELECT
    c.reading_hour,
    c.behavior_category,
    c.is_peak_hour,
    COUNT(*)                                AS reading_count,
    ROUND(AVG(c.kwh_consumed), 4)           AS avg_kwh,
    ROUND(MAX(c.kwh_consumed), 4)           AS max_kwh,
    ROUND(SUM(c.kwh_consumed), 2)           AS total_kwh,
    RANK() OVER (ORDER BY AVG(c.kwh_consumed) DESC) AS consumption_rank
FROM CONSUMPTION_LOGS c
GROUP BY c.reading_hour, c.behavior_category, c.is_peak_hour;

-- Q2: Household characteristics & appliance indicators vs monthly kWh & bill tiers
CREATE OR REPLACE VIEW VW_Q2_HOUSEHOLD_APPLIANCE_IMPACT AS
WITH hh_monthly AS (
    SELECT
        h.household_id,
        h.external_customer_id,
        h.customer_type,
        h.household_size,
        h.home_area_sqft,
        h.appliance_count,
        h.has_solar_panel,
        h.has_ev,
        h.contract_type,
        sm.tariff_scheme,
        EXTRACT(YEAR FROM c.reading_timestamp) AS billing_year,
        c.reading_month                        AS billing_month,
        SUM(c.kwh_consumed)                    AS monthly_kwh,
        AVG(c.ac_usage_hours)                  AS avg_ac_hrs,
        AVG(c.heater_usage_hours)              AS avg_heater_hrs,
        AVG(c.lighting_usage_hours)            AS avg_lighting_hrs,
        AVG(c.cooking_usage_hours)             AS avg_cooking_hrs,
        SUM(c.ev_charging_kwh)                 AS monthly_ev_kwh,
        AVG(c.appliance_influence_score)       AS avg_app_influence
    FROM HOUSEHOLDS h
    JOIN SMART_METERS sm ON sm.household_id = h.household_id
    JOIN CONSUMPTION_LOGS c ON c.household_id = h.household_id
    GROUP BY
        h.household_id, h.external_customer_id, h.customer_type,
        h.household_size, h.home_area_sqft, h.appliance_count,
        h.has_solar_panel, h.has_ev, h.contract_type, sm.tariff_scheme,
        EXTRACT(YEAR FROM c.reading_timestamp), c.reading_month
)
SELECT
    customer_type,
    has_ev,
    has_solar_panel,
    contract_type,
    CASE
        WHEN monthly_kwh <= 15 THEN 'Tier 1 (0-15 kWh)'
        WHEN monthly_kwh <= 50 THEN 'Tier 2 (15-50 kWh)'
        ELSE 'Tier 3 (>50 kWh)'
    END AS bill_tier_bracket,
    COUNT(*)                                AS household_months,
    ROUND(AVG(household_size), 2)           AS avg_household_size,
    ROUND(AVG(home_area_sqft), 1)           AS avg_home_area_sqft,
    ROUND(AVG(appliance_count), 1)          AS avg_appliance_count,
    ROUND(AVG(monthly_kwh), 3)              AS avg_monthly_kwh,
    ROUND(AVG(avg_ac_hrs), 3)               AS avg_ac_usage_hrs,
    ROUND(AVG(avg_heater_hrs), 3)           AS avg_heater_usage_hrs,
    ROUND(AVG(avg_lighting_hrs), 3)         AS avg_lighting_usage_hrs,
    ROUND(AVG(monthly_ev_kwh), 3)           AS avg_monthly_ev_kwh,
    ROUND(AVG(PKG_ENERGY_APP.FN_CALC_TIERED_BILL_RWF(tariff_scheme, monthly_kwh)), 2) AS avg_monthly_bill_rwf
FROM hh_monthly
GROUP BY
    customer_type, has_ev, has_solar_panel, contract_type,
    CASE
        WHEN monthly_kwh <= 15 THEN 'Tier 1 (0-15 kWh)'
        WHEN monthly_kwh <= 50 THEN 'Tier 2 (15-50 kWh)'
        ELSE 'Tier 3 (>50 kWh)'
    END;

-- Q3: Monthly & Seasonal Fluctuations
CREATE OR REPLACE VIEW VW_Q3_MONTHLY_SEASONAL_TREND AS
SELECT
    EXTRACT(YEAR FROM reading_timestamp)    AS reading_year,
    reading_month,
    TO_CHAR(TO_DATE(reading_month, 'MM'), 'Month') AS month_name,
    season,
    COUNT(*)                                AS total_readings,
    COUNT(DISTINCT household_id)            AS active_households,
    ROUND(SUM(kwh_consumed), 2)             AS total_kwh,
    ROUND(AVG(kwh_consumed), 4)             AS avg_hourly_kwh,
    ROUND(AVG(temperature_c), 2)            AS avg_temp_c,
    ROUND(AVG(humidity_percent), 2)         AS avg_humidity_pct,
    ROUND(100 * AVG(is_peak_hour), 2)       AS peak_hour_share_pct
FROM CONSUMPTION_LOGS
GROUP BY EXTRACT(YEAR FROM reading_timestamp), reading_month, season;

-- Q4: End-of-Month Forecast Comparison (Linear Regression vs Moving Average)
CREATE OR REPLACE VIEW VW_Q4_EOM_FORECAST_COMPARISON AS
WITH daily_usage AS (
    SELECT
        c.household_id,
        h.external_customer_id,
        h.customer_type,
        sm.tariff_scheme,
        EXTRACT(YEAR FROM c.reading_timestamp)  AS billing_year,
        c.reading_month                         AS billing_month,
        EXTRACT(DAY FROM c.reading_timestamp)   AS day_of_month,
        SUM(c.kwh_consumed)                     AS daily_kwh
    FROM CONSUMPTION_LOGS c
    JOIN HOUSEHOLDS h ON h.household_id = c.household_id
    JOIN SMART_METERS sm ON sm.household_id = h.household_id
    GROUP BY
        c.household_id, h.external_customer_id, h.customer_type, sm.tariff_scheme,
        EXTRACT(YEAR FROM c.reading_timestamp), c.reading_month, EXTRACT(DAY FROM c.reading_timestamp)
),
cum_daily AS (
    SELECT
        d.*,
        SUM(daily_kwh) OVER (
            PARTITION BY household_id, billing_year, billing_month
            ORDER BY day_of_month
        ) AS mtd_cumulative_kwh,
        EXTRACT(DAY FROM LAST_DAY(TO_DATE(billing_year || '-' || LPAD(billing_month, 2, '0') || '-01', 'YYYY-MM-DD'))) AS days_in_month
    FROM daily_usage d
)
SELECT
    household_id,
    external_customer_id,
    customer_type,
    tariff_scheme,
    billing_year,
    billing_month,
    COUNT(*)                                AS observed_days,
    MAX(day_of_month)                       AS latest_day_of_month,
    MAX(days_in_month)                      AS days_in_month,
    ROUND(SUM(daily_kwh), 3)                AS mtd_kwh,
    ROUND(AVG(daily_kwh), 3)                AS moving_avg_daily_kwh,
    -- Moving-Average Projection: daily average * total days in month
    ROUND(AVG(daily_kwh) * MAX(days_in_month), 3) AS projected_eom_kwh_ma,
    -- Linear Regression Projection on cumulative curve (fallback to MA if single day)
    ROUND(
        CASE
            WHEN COUNT(*) >= 2 AND NVL(REGR_SLOPE(mtd_cumulative_kwh, day_of_month), 0) > 0 THEN
                GREATEST(
                    SUM(daily_kwh),
                    REGR_INTERCEPT(mtd_cumulative_kwh, day_of_month) +
                    REGR_SLOPE(mtd_cumulative_kwh, day_of_month) * MAX(days_in_month)
                )
            ELSE AVG(daily_kwh) * MAX(days_in_month)
        END,
        3
    ) AS projected_eom_kwh_linear,
    PKG_ENERGY_APP.FN_CALC_TIERED_BILL_RWF(
        tariff_scheme,
        ROUND(AVG(daily_kwh) * MAX(days_in_month), 3)
    ) AS est_eom_bill_rwf_ma,
    PKG_ENERGY_APP.FN_CALC_TIERED_BILL_RWF(
        tariff_scheme,
        ROUND(
            CASE
                WHEN COUNT(*) >= 2 AND NVL(REGR_SLOPE(mtd_cumulative_kwh, day_of_month), 0) > 0 THEN
                    GREATEST(
                        SUM(daily_kwh),
                        REGR_INTERCEPT(mtd_cumulative_kwh, day_of_month) +
                        REGR_SLOPE(mtd_cumulative_kwh, day_of_month) * MAX(days_in_month)
                    )
                ELSE AVG(daily_kwh) * MAX(days_in_month)
            END,
            3
        )
    ) AS est_eom_bill_rwf_linear
FROM cum_daily
GROUP BY household_id, external_customer_id, customer_type, tariff_scheme, billing_year, billing_month;

-- Q5: Specific dates where daily consumption exceeded historical moving avg by > 40%
CREATE OR REPLACE VIEW VW_Q5_DAILY_SPIKE_OVER_40PCT AS
WITH daily_hh AS (
    SELECT
        c.household_id,
        h.external_customer_id,
        h.customer_type,
        h.has_ev,
        TRUNC(c.reading_timestamp)  AS reading_date,
        COUNT(*)                    AS hourly_readings,
        SUM(c.kwh_consumed)         AS daily_kwh,
        MAX(c.kwh_consumed)         AS peak_hourly_kwh,
        MAX(c.behavior_category)    AS dominant_behavior
    FROM CONSUMPTION_LOGS c
    JOIN HOUSEHOLDS h ON h.household_id = c.household_id
    GROUP BY c.household_id, h.external_customer_id, h.customer_type, h.has_ev, TRUNC(c.reading_timestamp)
),
with_hist AS (
    SELECT
        d.*,
        AVG(daily_kwh) OVER (
            PARTITION BY household_id
            ORDER BY reading_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS hist_moving_avg_kwh,
        COUNT(*) OVER (
            PARTITION BY household_id
            ORDER BY reading_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS prior_days_count
    FROM daily_hh d
)
SELECT
    household_id,
    external_customer_id,
    customer_type,
    has_ev,
    TO_CHAR(reading_date, 'YYYY-MM-DD') AS spike_date,
    hourly_readings,
    ROUND(daily_kwh, 3)                 AS daily_kwh,
    ROUND(hist_moving_avg_kwh, 3)       AS historical_moving_avg_kwh,
    ROUND(((daily_kwh - hist_moving_avg_kwh) / NULLIF(hist_moving_avg_kwh, 0)) * 100, 2) AS pct_above_moving_avg,
    ROUND(peak_hourly_kwh, 3)           AS peak_hourly_kwh,
    dominant_behavior
FROM with_hist
WHERE prior_days_count >= 3
  AND hist_moving_avg_kwh > 0
  AND daily_kwh > hist_moving_avg_kwh * 1.40;

-- Restricted Q&A Views ("Ask Your System")
CREATE OR REPLACE VIEW VW_QA_SYSTEM_OVERVIEW AS
SELECT
    (SELECT COUNT(*) FROM USERS) AS total_users,
    (SELECT COUNT(*) FROM USERS WHERE account_status = 'ACTIVE') AS active_users,
    (SELECT COUNT(*) FROM HOUSEHOLDS) AS total_households,
    (SELECT COUNT(*) FROM SMART_METERS) AS total_meters,
    (SELECT COUNT(*) FROM CONSUMPTION_LOGS) AS clean_consumption_logs,
    (SELECT ROUND(NVL(SUM(kwh_consumed), 0), 2) FROM CONSUMPTION_LOGS) AS total_kwh_recorded,
    (SELECT ROUND(NVL(AVG(kwh_consumed), 0), 4) FROM CONSUMPTION_LOGS) AS avg_hourly_kwh,
    (SELECT COUNT(*) FROM ETL_REJECTION_LOG) AS total_rejected_staging_rows,
    (SELECT COUNT(*) FROM BUDGET_ALERTS) AS total_budget_alerts,
    (SELECT COUNT(*) FROM AUDIT_HISTORY) AS total_audit_events
FROM DUAL;

CREATE OR REPLACE VIEW VW_QA_ETL_SUMMARY AS
SELECT
    b.batch_id,
    b.batch_name,
    b.source_file,
    b.status,
    b.total_staged_rows,
    b.valid_inserted_rows,
    b.standardized_rows,
    b.rejected_rows,
    b.missing_value_rejects,
    b.format_error_rejects,
    b.duplicate_rejects,
    b.outlier_rejects,
    b.unit_mismatch_rejects,
    b.summary_notes
FROM ETL_BATCH_SUMMARY b;

CREATE OR REPLACE VIEW VW_QA_BUDGET_ALERTS AS
SELECT
    a.alert_id,
    h.external_customer_id,
    h.customer_type,
    h.neighborhood_zone,
    a.billing_year,
    a.billing_month,
    a.alert_type,
    a.threshold_pct,
    a.actual_pct,
    a.current_kwh,
    a.budget_kwh_limit,
    a.alert_message,
    a.is_acknowledged,
    TO_CHAR(a.created_at, 'YYYY-MM-DD HH24:MI:SS') AS created_at
FROM BUDGET_ALERTS a
JOIN HOUSEHOLDS h ON h.household_id = a.household_id;

CREATE OR REPLACE VIEW VW_QA_TARIFF_SCHEDULE AS
SELECT
    tariff_scheme,
    tier_number,
    tier_name,
    min_kwh,
    max_kwh,
    rate_per_kwh_rwf,
    is_active
FROM TARIFF_TIERS
ORDER BY tariff_scheme, tier_number;
