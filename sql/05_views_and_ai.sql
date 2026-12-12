-- ============================================================================
-- COURSE: INSY 8311 - Database Development with PL/SQL
-- PROJECT: Rwandan Agricultural Market Prices and Food Security Intelligence System
-- SCRIPT: 05_views_and_ai.sql (5 Business Views + Read-Only AI Security Layer)
-- ============================================================================

-- 1. Q1: Beans price surge (latest 3 months vs prior 3 months per market)
CREATE OR REPLACE VIEW v_q1_beans_price_surge AS
WITH beans_prices AS (
    SELECT d.market_id,
           m.market_name,
           p.province_name,
           d.price_date,
           d.unit_price_rwf,
           MAX(d.price_date) OVER (PARTITION BY d.market_id) AS max_dt
    FROM daily_market_prices d
    JOIN markets m ON d.market_id = m.market_id
    JOIN provinces p ON m.province_id = p.province_id
    JOIN commodities c ON d.commodity_id = c.commodity_id
    WHERE LOWER(c.commodity_name) LIKE '%beans%'
),
agg_periods AS (
    SELECT market_id,
           market_name,
           province_name,
           ROUND(AVG(CASE WHEN price_date >= ADD_MONTHS(max_dt, -3)
                          THEN unit_price_rwf END), 2) AS latest_3m_avg_rwf,
           ROUND(AVG(CASE WHEN price_date <  ADD_MONTHS(max_dt, -3)
                           AND price_date >= ADD_MONTHS(max_dt, -6)
                          THEN unit_price_rwf END), 2) AS prior_3m_avg_rwf
    FROM beans_prices
    GROUP BY market_id, market_name, province_name
)
SELECT market_id,
       market_name,
       province_name,
       prior_3m_avg_rwf,
       latest_3m_avg_rwf,
       ROUND(((latest_3m_avg_rwf - prior_3m_avg_rwf) / NULLIF(prior_3m_avg_rwf, 0)) * 100, 2) AS pct_increase
FROM agg_periods
WHERE prior_3m_avg_rwf IS NOT NULL
  AND latest_3m_avg_rwf IS NOT NULL;

-- 2. Q2: Maize average price by region type (URBAN vs RURAL) and province
CREATE OR REPLACE VIEW v_q2_maize_kigali_vs_rural AS
SELECT p.region_type,
       p.province_name,
       ROUND(AVG(d.unit_price_rwf), 2) AS avg_maize_price_rwf,
       COUNT(*) AS observation_count
FROM daily_market_prices d
JOIN markets m ON d.market_id = m.market_id
JOIN provinces p ON m.province_id = p.province_id
JOIN commodities c ON d.commodity_id = c.commodity_id
WHERE LOWER(c.commodity_name) = 'maize'
GROUP BY p.region_type, p.province_name;

-- 3. Q3: Seasonal / price volatility (coefficient of variation) by commodity
CREATE OR REPLACE VIEW v_q3_seasonal_volatility AS
SELECT c.commodity_id,
       c.commodity_name,
       cat.category_name,
       ROUND(AVG(d.unit_price_rwf), 2) AS mean_price_rwf,
       ROUND(STDDEV(d.unit_price_rwf), 2) AS stddev_price_rwf,
       ROUND((STDDEV(d.unit_price_rwf) / NULLIF(AVG(d.unit_price_rwf), 0)) * 100, 2) AS coeff_of_variation_pct
FROM daily_market_prices d
JOIN commodities c ON d.commodity_id = c.commodity_id
JOIN commodity_categories cat ON c.category_id = cat.category_id
GROUP BY c.commodity_id, c.commodity_name, cat.category_name
HAVING AVG(d.unit_price_rwf) > 0;

-- 4. Q4: Top trading hubs by bulk transaction volume and value
CREATE OR REPLACE VIEW v_q4_top_trading_hubs AS
SELECT m.market_id,
       m.market_name,
       p.province_name,
       m.is_hub,
       NVL(SUM(b.quantity_kg), 0) AS total_volume_kg,
       NVL(SUM(b.total_value_rwf), 0) AS total_trade_value_rwf
FROM markets m
JOIN provinces p ON m.province_id = p.province_id
LEFT JOIN bulk_transactions b
       ON m.market_id = b.market_id
      AND b.shipment_status <> 'CANCELLED'
GROUP BY m.market_id, m.market_name, p.province_name, m.is_hub;

-- 5. Q5: Price forecasts view (5th business view)
CREATE OR REPLACE VIEW v_q5_price_forecasts_summary AS
SELECT f.forecast_id,
       f.commodity_id,
       c.commodity_name,
       f.province_id,
       p.province_name,
       f.forecast_month,
       f.model_used,
       f.predicted_price,
       f.mae_score,
       f.generated_at
FROM price_forecasts f
JOIN commodities c ON f.commodity_id = c.commodity_id
LEFT JOIN provinces p ON f.province_id = p.province_id;

-- 6. Unified AI Knowledge Base View
CREATE OR REPLACE VIEW v_ai_knowledge_base AS
SELECT topic, fact_text FROM (
    SELECT 'Q1_BEANS_SURGE' AS topic,
           market_name || ' (' || province_name || '): Beans rose ' || pct_increase || '% (from '
           || prior_3m_avg_rwf || ' to ' || latest_3m_avg_rwf || ' RWF/KG)' AS fact_text
    FROM v_q1_beans_price_surge
    FETCH FIRST 5 ROWS ONLY
)
UNION ALL
SELECT 'Q2_MAIZE_REGIONAL' AS topic,
       region_type || ' - ' || province_name || ': Average Maize price is '
       || avg_maize_price_rwf || ' RWF/KG (' || observation_count || ' records)' AS fact_text
FROM v_q2_maize_kigali_vs_rural
UNION ALL
SELECT topic, fact_text FROM (
    SELECT 'Q3_VOLATILITY' AS topic,
           commodity_name || ' (' || category_name || '): Volatility CV = '
           || coeff_of_variation_pct || '%, Mean Price = ' || mean_price_rwf || ' RWF' AS fact_text
    FROM v_q3_seasonal_volatility
    FETCH FIRST 5 ROWS ONLY
)
UNION ALL
SELECT topic, fact_text FROM (
    SELECT 'Q4_TRADING_HUBS' AS topic,
           market_name || ' (' || province_name || ', Hub=' || is_hub || '): Total Volume = '
           || total_volume_kg || ' KG worth ' || total_trade_value_rwf || ' RWF' AS fact_text
    FROM v_q4_top_trading_hubs
    FETCH FIRST 5 ROWS ONLY
)
UNION ALL
SELECT 'Q5_FORECAST' AS topic,
       commodity_name || ' forecast for ' || TO_CHAR(forecast_month, 'YYYY-MM')
       || ' using ' || model_used || ': Predicted Price = ' || predicted_price
       || ' RWF/KG (MAE = ' || mae_score || ')' AS fact_text
FROM v_q5_price_forecasts_summary;



SELECT * FROM v_ai_knowledge_base;