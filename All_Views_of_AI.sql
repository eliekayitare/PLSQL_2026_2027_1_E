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
-- 4. View: Peak Travel Months & Seasonal Trends by Country/Region
CREATE OR REPLACE VIEW vw_ai_seasonality AS
SELECT c.country_name,
       r.region_name,
       ts.record_month,
       ROUND(AVG(ts.tourist_arrivals)) AS avg_monthly_arrivals
  FROM tourism_stats ts
  JOIN countries c ON ts.country_id = c.country_id
  JOIN regions r ON c.region_id = r.region_id
 WHERE ts.record_month IS NOT NULL
 GROUP BY c.country_name, r.region_name, ts.record_month;

-- 5. View: Specific Cultural & Natural Attractions + Infrastructure Scores
CREATE OR REPLACE VIEW vw_ai_attractions_infra AS
SELECT c.country_name,
       r.region_name,
       a.attraction_name,
       hc.asset_group AS attraction_type,
       a.is_unesco,
       a.visitor_rating,
       ROUND(AVG(im.air_connectivity_index), 1) AS air_connectivity,
       ROUND(AVG(im.visa_openness_score), 1)    AS visa_openness
  FROM countries c
  JOIN regions r ON c.region_id = r.region_id
  LEFT JOIN attractions a ON c.country_id = a.country_id
  LEFT JOIN heritage_categories hc ON a.category_id = hc.category_id
  LEFT JOIN infrastructure_metrics im ON c.country_id = im.country_id
 GROUP BY c.country_name, r.region_name, a.attraction_name, hc.asset_group, a.is_unesco, a.visitor_rating;

-- 4. View: Peak Travel Months & Seasonal Trends by Country/Region
CREATE OR REPLACE VIEW vw_ai_seasonality AS
SELECT c.country_name,
       r.region_name,
       ts.record_month,
       ROUND(AVG(ts.tourist_arrivals)) AS avg_monthly_arrivals
  FROM tourism_stats ts
  JOIN countries c ON ts.country_id = c.country_id
  JOIN regions r ON c.region_id = r.region_id
 WHERE ts.record_month IS NOT NULL
 GROUP BY c.country_name, r.region_name, ts.record_month;

-- 5. View: Specific Cultural & Natural Attractions + Infrastructure Scores
CREATE OR REPLACE VIEW vw_ai_attractions_infra AS
SELECT c.country_name,
       r.region_name,
       a.attraction_name,
       hc.asset_group AS attraction_type,
       a.is_unesco,
       a.visitor_rating,
       ROUND(AVG(im.air_connectivity_index), 1) AS air_connectivity,
       ROUND(AVG(im.visa_openness_score), 1)    AS visa_openness
  FROM countries c
  JOIN regions r ON c.region_id = r.region_id
  LEFT JOIN attractions a ON c.country_id = a.country_id
  LEFT JOIN heritage_categories hc ON a.category_id = hc.category_id
  LEFT JOIN infrastructure_metrics im ON c.country_id = im.country_id
 GROUP BY c.country_name, r.region_name, a.attraction_name, hc.asset_group, a.is_unesco, a.visitor_rating;

