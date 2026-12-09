-- Phase 9: the numbers behind the findings (docs/findings.md), exported to CSV for the charts.
-- Every figure comes from the views of phases 3-6, read now: re-run after a new import or a new
-- forecast and the charts follow (docs/findings/make_charts.py).
-- Aggregates only (Rwanda, quintiles, districts): no household or person row leaves the database.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@09_findings/findings_data.sql'
SET TERMOUT OFF FEEDBACK OFF VERIFY OFF TRIMSPOOL ON PAGESIZE 50000 LINESIZE 400
SET MARKUP CSV ON QUOTE OFF

-- F1. Social protection misses most poor households (VUP DS, CPW, EPW, NSDS; weighted households)
SPOOL ../docs/findings/data/f1_targeting.csv
SELECT 'coverage of poor households' AS measure,
       ROUND(100 * SUM(weight * poor_flag * supported) / SUM(weight * poor_flag), 1) AS pct
  FROM v_household_support
UNION ALL
SELECT 'exclusion error',
       ROUND(100 - 100 * SUM(weight * poor_flag * supported) / SUM(weight * poor_flag), 1)
  FROM v_household_support
UNION ALL
SELECT 'inclusion error',
       ROUND(100 * SUM(weight * (1 - poor_flag) * supported) / SUM(weight * supported), 1)
  FROM v_household_support;
SPOOL OFF

SPOOL ../docs/findings/data/f1_quintiles.csv
SELECT quintile, ROUND(households) AS households, ROUND(supported) AS supported,
       coverage_pct, share_of_support_pct
  FROM v_support_by_quintile ORDER BY quintile;
SPOOL OFF

-- F2. Support does not follow need between districts
SPOOL ../docs/findings/data/f2_support_vs_need.csv
SELECT district, province, ROUND(poor_households) AS poor_households, poor_covered_pct,
       need_share_pct, support_share_pct, support_to_need, underserved_rank
  FROM v_support_vs_need ORDER BY support_to_need;
SPOOL OFF

-- F3. Water is the largest service gap (population-weighted, %)
SPOOL ../docs/findings/data/f3_gaps_rwanda.csv
SELECT 'no basic drinking water' AS gap,
       ROUND(100 * SUM(h.weight * h.hh_size * v.water_gap) / SUM(h.weight * h.hh_size), 2) AS pct
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'below the poverty line',
       ROUND(100 * SUM(h.weight * h.hh_size * v.poor_flag) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'health facility over 60 min away',
       ROUND(100 * SUM(h.weight * h.hh_size * v.health_gap) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'no improved sanitation',
       ROUND(100 * SUM(h.weight * h.hh_size * v.sanitation_gap) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'catastrophic health spending',
       ROUND(100 * SUM(CASE WHEN v.is_catastrophic = 'Y' THEN h.weight * h.hh_size END) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id;
SPOOL OFF

SPOOL ../docs/findings/data/f3_water_districts.csv
SELECT district, province, water_gap_pct, sanitation_gap_pct, health_gap_pct, poor_pct, need_rank
  FROM v_district_need ORDER BY water_gap_pct DESC;
SPOOL OFF

-- F4. Poverty reduction is stalling in some districts, and the forecast is only a direction
SPOOL ../docs/findings/data/f4_forecast.csv
SELECT district, rate_now AS rate_2024, forecast_rate AS forecast_2027, fall_per_year, alert
  FROM v_district_forecast ORDER BY fall_per_year;
SPOOL OFF

SPOOL ../docs/findings/data/f4_accuracy.csv
SELECT method, mae_points, rmse_points, is_selected
  FROM v_forecast_accuracy ORDER BY mae_points;
SPOOL OFF

SET MARKUP CSV OFF
SET TERMOUT ON
PROMPT CSV files written to docs/findings/data: f1_targeting, f1_quintiles, f2_support_vs_need,
PROMPT f3_gaps_rwanda, f3_water_districts, f4_forecast, f4_accuracy.
PROMPT Next, from the repo folder:  python docs/findings/make_charts.py
EXIT
