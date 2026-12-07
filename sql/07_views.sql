SET DEFINE OFF
-- =====================================================================
-- File    : 07_views.sql
-- Purpose : Read-only views that answer the 5 proposal questions.
--           The AI assistant ("Ask your system") may ONLY read these views.
-- =====================================================================

-- Base: every cleaned NISR figure with names instead of ids
CREATE OR REPLACE VIEW v_crop_stats AS
SELECT s.survey_year, s.season_code, s.season_label,
       p.province_name, d.district_name, c.crop_name, c.crop_category,
       ROUND(n.cultivated_area_ha, 2) AS cultivated_area_ha,
       ROUND(n.harvested_area_ha, 2)  AS harvested_area_ha,
       ROUND(n.yield_kg_ha, 1)        AS yield_kg_ha,
       ROUND(n.production_mt, 2)      AS production_mt
  FROM nisr_crop_stats n
  JOIN seasons s   ON s.season_id = n.season_id
  JOIN districts d ON d.district_id = n.district_id
  JOIN provinces p ON p.province_id = d.province_id
  JOIN crops c     ON c.crop_id = n.crop_id;

-- Q1 Which crops have the highest production in each district? (yearly, A+B+C)
CREATE OR REPLACE VIEW v_q1_top_crops_by_district AS
SELECT survey_year, province_name, district_name, crop_name, crop_category,
       annual_production_mt,
       RANK() OVER (PARTITION BY survey_year, district_name ORDER BY annual_production_mt DESC) AS crop_rank
  FROM (SELECT survey_year, province_name, district_name, crop_name, crop_category,
               ROUND(SUM(production_mt), 1) AS annual_production_mt
          FROM v_crop_stats
         WHERE production_mt > 0
         GROUP BY survey_year, province_name, district_name, crop_name, crop_category);

-- Q2a Post-harvest loss, sold and stored share by crop (NISR use-of-production tables)
CREATE OR REPLACE VIEW v_q2_loss_by_crop AS
SELECT s.survey_year, s.season_code, c.crop_name,
       MAX(CASE WHEN u.use_category = 'POST_HARVEST_LOSS' THEN u.use_pct END) AS loss_pct,
       MAX(CASE WHEN u.use_category = 'SOLD'              THEN u.use_pct END) AS sold_pct,
       MAX(CASE WHEN u.use_category = 'STORED'            THEN u.use_pct END) AS stored_pct,
       MAX(CASE WHEN u.use_category = 'OWN_CONSUMPTION'   THEN u.use_pct END) AS own_consumption_pct
  FROM nisr_production_use u
  JOIN seasons s ON s.season_id = u.season_id
  JOIN crops c   ON c.crop_id = u.crop_id
 GROUP BY s.survey_year, s.season_code, c.crop_name;

-- Q2b Which districts have the highest post-harvest loss rates?
-- estimated loss = district production of each crop x NISR loss % of that crop in that season
CREATE OR REPLACE VIEW v_q2_district_loss_rates AS
SELECT survey_year, district_name, province_name,
       ROUND(SUM(production_mt), 1)                                   AS production_mt,
       ROUND(SUM(production_mt * loss_pct / 100), 1)                  AS est_loss_mt,
       ROUND(SUM(production_mt * loss_pct / 100) / NULLIF(SUM(production_mt), 0) * 100, 2) AS est_loss_rate_pct,
       RANK() OVER (PARTITION BY survey_year
                    ORDER BY SUM(production_mt * loss_pct / 100) / NULLIF(SUM(production_mt), 0) DESC) AS loss_rank
  FROM (SELECT cs.survey_year, cs.district_name, cs.province_name, cs.production_mt, l.loss_pct
          FROM v_crop_stats cs
          JOIN v_q2_loss_by_crop l
            ON l.survey_year = cs.survey_year AND l.season_code = cs.season_code AND l.crop_name = cs.crop_name
         WHERE cs.production_mt > 0 AND l.loss_pct IS NOT NULL)
 GROUP BY survey_year, district_name, province_name;

-- Q3 How does fertiliser use relate to yield per hectare?
CREATE OR REPLACE VIEW v_q3_fertilizer_vs_yield AS
SELECT cs.survey_year, cs.season_code, cs.district_name, cs.crop_name,
       cs.yield_kg_ha, cs.harvested_area_ha,
       fi.pct_value AS inorganic_fert_pct_farmers,
       fo.pct_value AS organic_fert_pct_farmers
  FROM v_crop_stats cs
  JOIN seasons s   ON s.survey_year = cs.survey_year AND s.season_code = cs.season_code
  JOIN districts d ON d.district_name = cs.district_name
  LEFT JOIN nisr_fertilizer_use fi ON fi.season_id = s.season_id AND fi.district_id = d.district_id
       AND fi.fertilizer_type = 'INORGANIC' AND fi.indicator_code = 'PCT_FARMERS' AND fi.farmer_type = 'OVERALL'
  LEFT JOIN nisr_fertilizer_use fo ON fo.season_id = s.season_id AND fo.district_id = d.district_id
       AND fo.fertilizer_type = 'ORGANIC' AND fo.indicator_code = 'PCT_FARMERS' AND fo.farmer_type = 'OVERALL'
 WHERE cs.yield_kg_ha > 0 AND cs.harvested_area_ha >= 100;

-- Q3 summary: correlation between % of farmers using inorganic fertilizer and yield, per crop
CREATE OR REPLACE VIEW v_q3_fert_yield_correlation AS
SELECT crop_name, season_code,
       COUNT(*) AS observations,
       ROUND(CORR(inorganic_fert_pct_farmers, yield_kg_ha), 3) AS corr_inorganic_yield,
       ROUND(AVG(CASE WHEN inorganic_fert_pct_farmers >= 50 THEN yield_kg_ha END)) AS avg_yield_high_fert,
       ROUND(AVG(CASE WHEN inorganic_fert_pct_farmers <  20 THEN yield_kg_ha END)) AS avg_yield_low_fert
  FROM v_q3_fertilizer_vs_yield
 WHERE inorganic_fert_pct_farmers IS NOT NULL
 GROUP BY crop_name, season_code
HAVING COUNT(*) >= 20;

-- Q4 What quantities are sold, stored and lost? (national, MT)
CREATE OR REPLACE VIEW v_q4_production_use AS
SELECT p.survey_year, p.season_code, p.crop_name,
       ROUND(p.production_mt, 1)                                    AS production_mt,
       l.sold_pct, l.stored_pct, l.loss_pct, l.own_consumption_pct,
       ROUND(p.production_mt * l.sold_pct   / 100, 1)               AS sold_mt,
       ROUND(p.production_mt * l.stored_pct / 100, 1)               AS stored_mt,
       ROUND(p.production_mt * l.loss_pct   / 100, 1)               AS lost_mt,
       ROUND(p.production_mt * l.own_consumption_pct / 100, 1)      AS own_consumption_mt
  FROM (SELECT survey_year, season_code, crop_name, SUM(production_mt) production_mt
          FROM v_crop_stats GROUP BY survey_year, season_code, crop_name) p
  JOIN v_q2_loss_by_crop l
    ON l.survey_year = p.survey_year AND l.season_code = p.season_code AND l.crop_name = p.crop_name;

CREATE OR REPLACE VIEW v_q4_use_summary AS
SELECT survey_year,
       ROUND(SUM(production_mt)) AS production_mt,
       ROUND(SUM(sold_mt))       AS sold_mt,
       ROUND(SUM(stored_mt))     AS stored_mt,
       ROUND(SUM(lost_mt))       AS lost_mt,
       ROUND(SUM(own_consumption_mt)) AS own_consumption_mt,
       ROUND(SUM(sold_mt)   / NULLIF(SUM(production_mt), 0) * 100, 1) AS sold_share_pct,
       ROUND(SUM(stored_mt) / NULLIF(SUM(production_mt), 0) * 100, 1) AS stored_share_pct,
       ROUND(SUM(lost_mt)   / NULLIF(SUM(production_mt), 0) * 100, 1) AS lost_share_pct
  FROM v_q4_production_use
 GROUP BY survey_year;

-- Q5 Which districts have the lowest recorded yields?
-- yield index = district yield / national yield of the same crop & season (100 = national average)
-- (written with analytic SUMs instead of a join: avoids an ORA-00600 optimizer bug in XE 21c)
CREATE OR REPLACE VIEW v_q5_lowest_yields AS
SELECT survey_year, season_code, district_name, province_name, crop_name,
       yield_kg_ha, national_yield_kg_ha,
       ROUND(yield_kg_ha / NULLIF(national_yield_kg_ha, 0) * 100, 1) AS yield_index,
       RANK() OVER (PARTITION BY survey_year, season_code, crop_name ORDER BY yield_kg_ha) AS low_rank
  FROM (SELECT cs.*,
               ROUND(SUM(CASE WHEN harvested_area_ha > 0 AND production_mt > 0 THEN production_mt END)
                         OVER (PARTITION BY survey_year, season_code, crop_name) * 1000
                     / NULLIF(SUM(CASE WHEN harvested_area_ha > 0 AND production_mt > 0 THEN harvested_area_ha END)
                         OVER (PARTITION BY survey_year, season_code, crop_name), 0), 1) AS national_yield_kg_ha
          FROM v_crop_stats cs)
 WHERE yield_kg_ha > 0 AND harvested_area_ha >= 100;

CREATE OR REPLACE VIEW v_q5_district_yield_index AS
SELECT survey_year, district_name, province_name,
       COUNT(*) AS crops_compared,
       ROUND(AVG(yield_index), 1) AS avg_yield_index,
       RANK() OVER (PARTITION BY survey_year ORDER BY AVG(yield_index)) AS lowest_rank
  FROM v_q5_lowest_yields
 GROUP BY survey_year, district_name, province_name;

-- Prediction results
CREATE OR REPLACE VIEW v_forecasts AS
SELECT d.district_name, c.crop_name, f.season_code, f.target_year,
       ROUND(f.last_actual_mt, 1)      AS last_actual_mt,
       ROUND(f.ma_forecast_mt, 1)      AS moving_avg_forecast_mt,
       ROUND(f.lt_forecast_mt, 1)      AS linear_trend_forecast_mt,
       f.ma_backtest_err_pct, f.lt_backtest_err_pct, f.chosen_method,
       ROUND(f.chosen_forecast_mt, 1)  AS chosen_forecast_mt,
       ROUND((f.chosen_forecast_mt - f.last_actual_mt) / NULLIF(f.last_actual_mt, 0) * 100, 1) AS change_pct
  FROM production_forecasts f
  JOIN districts d ON d.district_id = f.district_id
  JOIN crops c     ON c.crop_id = f.crop_id;

-- Alerts with names
CREATE OR REPLACE VIEW v_alerts AS
SELECT a.alert_id, a.alert_type, a.severity, a.alert_status, d.district_name, c.crop_name,
       s.season_label, a.production_id, a.metric_value, a.message, a.created_at,
       u.username AS reviewed_by, a.reviewed_at, a.review_note
  FROM alerts a
  LEFT JOIN districts d    ON d.district_id = a.district_id
  LEFT JOIN crops c        ON c.crop_id = a.crop_id
  LEFT JOIN seasons s      ON s.season_id = a.season_id
  LEFT JOIN system_users u ON u.user_id = a.reviewed_by;

-- Records entered in the system (simulated demo operations)
CREATE OR REPLACE VIEW v_recorded_production AS
SELECT cp.production_id, f.full_name AS farmer, d.district_name, pl.plot_code, pl.area_ha,
       c.crop_name, s.season_label, cp.harvest_date, cp.harvest_qty_kg, cp.yield_kg_ha,
       NVL(SUM(CASE WHEN e.event_type = 'SALE'    THEN e.quantity_kg END), 0) AS sold_kg,
       NVL(SUM(CASE WHEN e.event_type = 'STORAGE' THEN e.quantity_kg END), 0) AS stored_kg,
       NVL(SUM(CASE WHEN e.event_type = 'LOSS'    THEN e.quantity_kg END), 0) AS lost_kg,
       ROUND(NVL(SUM(CASE WHEN e.event_type = 'LOSS' THEN e.quantity_kg END), 0) / cp.harvest_qty_kg * 100, 2) AS loss_rate_pct,
       cp.production_status, cp.data_source
  FROM crop_production cp
  JOIN plots pl    ON pl.plot_id = cp.plot_id
  JOIN farmers f   ON f.farmer_id = pl.farmer_id
  JOIN districts d ON d.district_id = pl.district_id
  JOIN crops c     ON c.crop_id = cp.crop_id
  JOIN seasons s   ON s.season_id = cp.season_id
  LEFT JOIN post_harvest_events e ON e.production_id = cp.production_id
 GROUP BY cp.production_id, f.full_name, d.district_name, pl.plot_code, pl.area_ha, c.crop_name,
          s.season_label, cp.harvest_date, cp.harvest_qty_kg, cp.yield_kg_ha, cp.production_status, cp.data_source;

-- ETL report: what was loaded and rejected, per run
CREATE OR REPLACE VIEW v_etl_load_report AS
SELECT r.run_id, r.started_at, r.rows_read, r.rows_loaded, r.rows_rejected,
       x.reject_category, x.rejected_rows
  FROM etl_load_runs r
  LEFT JOIN (SELECT run_id, reject_category, COUNT(*) rejected_rows
               FROM etl_rejected_records GROUP BY run_id, reject_category) x
    ON x.run_id = r.run_id;

-- Catalogue the AI assistant reads to know which views exist
CREATE OR REPLACE VIEW v_ai_catalog AS
SELECT view_name FROM user_views
 WHERE view_name LIKE 'V\_Q%' ESCAPE '\'
    OR view_name IN ('V_CROP_STATS','V_FORECASTS','V_ALERTS','V_RECORDED_PRODUCTION');

SELECT view_name FROM user_views ORDER BY 1;
PROMPT === 07_views.sql completed ===
