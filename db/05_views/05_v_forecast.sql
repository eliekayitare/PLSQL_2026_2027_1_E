-- Phase 6: poverty forecast results. Definitions and caveats: docs/metrics.md

-- 1. Backtest accuracy of each method, in percentage points of poverty, over the districts.
--    The last row is a BENCHMARK, not a method: "nothing changes" (the round before predicts
--    the newest round as it is). A method is only useful if it beats this benchmark.
CREATE OR REPLACE VIEW v_forecast_accuracy AS
SELECT method,
       COUNT(*)                                                 AS districts,
       ROUND(AVG(backtest_error), 2)                            AS mae_points,
       ROUND(SQRT(AVG(POWER(forecast_rate - actual_rate, 2))), 2) AS rmse_points,
       ROUND(MAX(backtest_error), 2)                            AS max_error_points,
       MAX(is_selected)                                         AS is_selected
  FROM poverty_forecast
 WHERE is_backtest = 'Y'
 GROUP BY method
UNION ALL
SELECT 'NO_CHANGE (benchmark)', COUNT(*),
       ROUND(AVG(ABS(rate_before - rate_last)), 2),
       ROUND(SQRT(AVG(POWER(rate_before - rate_last, 2))), 2),
       ROUND(MAX(ABS(rate_before - rate_last)), 2),
       'N'
  FROM (SELECT location_id,
               MAX(CASE WHEN n = 2 THEN poverty_rate END) AS rate_before,
               MAX(CASE WHEN n = 1 THEN poverty_rate END) AS rate_last
          FROM (SELECT location_id, poverty_rate,
                       ROW_NUMBER() OVER (PARTITION BY location_id ORDER BY eicv_round DESC) AS n
                  FROM poverty_history
                 WHERE poverty_line = 'OLD_2014')
         WHERE n <= 2
         GROUP BY location_id);

-- 2. The forecast in use (selected method), per district, next to the latest published rate
--    and the other method's forecast; plus the alert that trigger T6 wrote, if any.
CREATE OR REPLACE VIEW v_district_forecast AS
SELECT l.name                AS district,
       h.poverty_rate        AS rate_now,
       f.base_year,
       f.forecast_rate,
       f.target_year,
       f.method,
       o.forecast_rate       AS other_method_rate,
       ROUND((h.poverty_rate - f.forecast_rate) / (f.target_year - f.base_year), 2) AS fall_per_year,
       (SELECT MAX(a.severity) FROM alert a
         WHERE a.alert_type = 'FORECAST' AND a.location_id = f.location_id) AS alert
  FROM poverty_forecast f
  JOIN location l        ON l.location_id = f.location_id
  JOIN poverty_history h ON h.location_id = f.location_id AND h.mid_year = f.base_year
                        AND h.poverty_line = 'NEW_2024'
  LEFT JOIN poverty_forecast o ON o.location_id = f.location_id AND o.target_year = f.target_year
                              AND o.is_backtest = 'N' AND o.method <> f.method
 WHERE f.is_backtest = 'N'
   AND f.is_selected = 'Y';
