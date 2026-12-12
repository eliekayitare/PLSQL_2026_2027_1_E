-- Analytics, materialized views, and partition checks (run as EQ_APP after 10_views_forecast.sql).

-- 1. Materialized view: region-year summary
CREATE MATERIALIZED VIEW mv_region_year_stats
BUILD IMMEDIATE
REFRESH COMPLETE ON DEMAND
AS
SELECT g.region_name,
       EXTRACT(YEAR FROM e.event_time)                                      AS year,
       COUNT(*)                                                             AS earthquakes,
       SUM(CASE WHEN e.magnitude >= 5 AND e.depth_km < 70 THEN 1 ELSE 0 END) AS damaging,
       MAX(e.magnitude)                                                     AS max_magnitude,
       ROUND(AVG(e.depth_km), 1)                                            AS avg_depth_km
FROM   earthquakes e
JOIN   regions g ON g.region_id = e.region_id
WHERE  e.event_type = 'earthquake'
GROUP  BY g.region_name, EXTRACT(YEAR FROM e.event_time);

GRANT SELECT ON mv_region_year_stats TO eq_reader;

-- Refresh after a load (admin only: the role check runs in PL/SQL)
CREATE OR REPLACE PROCEDURE refresh_gold_layer (p_user_id IN NUMBER) IS
    v_rows NUMBER;
BEGIN
    pkg_security.begin_action(p_user_id, 'RUN_LOAD');
    DBMS_MVIEW.REFRESH('MV_REGION_YEAR_STATS', 'C');
    SELECT COUNT(*) INTO v_rows FROM mv_region_year_stats;
    DBMS_OUTPUT.PUT_LINE('OK: Summary table refreshed by ' || pkg_security.app_user_name ||
                         ' (' || v_rows || ' region-year rows).');
    pkg_security.end_action;
EXCEPTION
    WHEN OTHERS THEN pkg_security.end_action; RAISE;
END refresh_gold_layer;
/

-- 2. Data-quality metrics: completeness % per raw column, per load
CREATE OR REPLACE VIEW v_data_quality AS
WITH t AS (
    SELECT load_id,
           COUNT(*)                         AS total_rows,
           COUNT(TRIM(event_id))            AS event_id,
           COUNT(TRIM(time_str))            AS event_time,
           COUNT(TRIM(latitude))            AS latitude,
           COUNT(TRIM(mag))                 AS magnitude,
           COUNT(TRIM(depth))               AS depth,
           COUNT(TRIM(mag_type))            AS mag_type,
           COUNT(TRIM(place))               AS place,
           COUNT(TRIM(nst))                 AS stations,
           COUNT(TRIM(gap))                 AS gap,
           COUNT(TRIM(dmin))                AS dmin,
           COUNT(TRIM(horizontal_error))    AS horizontal_error,
           COUNT(TRIM(mag_error))           AS mag_error
    FROM   eq_raw
    GROUP  BY load_id
)
SELECT load_id, column_name, filled, total_rows,
       ROUND(100 * filled / total_rows, 2) AS pct_complete
FROM   t
UNPIVOT (filled FOR column_name IN (
    event_id AS 'event_id', event_time AS 'time', latitude AS 'latitude',
    magnitude AS 'mag', depth AS 'depth', mag_type AS 'magType', place AS 'place',
    stations AS 'nst', gap AS 'gap', dmin AS 'dmin',
    horizontal_error AS 'horizontalError', mag_error AS 'magError'));

-- 3. Window analytics: rolling 12-month and 3-month averages per region
CREATE OR REPLACE VIEW v_rolling_activity AS
SELECT g.region_name,
       m.month_start,
       m.cnt AS damaging_this_month,
       SUM(m.cnt) OVER (PARTITION BY m.region_id ORDER BY m.month_start
                        ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)          AS rolling_12_months,
       ROUND(AVG(m.cnt) OVER (PARTITION BY m.region_id ORDER BY m.month_start
                              ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS avg_last_3_months
FROM   v_monthly_damaging m
JOIN   regions g ON g.region_id = m.region_id;

-- 4. Spatial binning: 2 x 2 degree grid cells
CREATE OR REPLACE VIEW v_ai_hotspots AS
SELECT FLOOR(latitude / 2) * 2 + 1                                          AS cell_lat,
       FLOOR(longitude / 2) * 2 + 1                                         AS cell_lon,
       COUNT(*)                                                             AS earthquakes,
       SUM(CASE WHEN magnitude >= 5 AND depth_km < 70 THEN 1 ELSE 0 END)    AS damaging,
       MAX(magnitude)                                                       AS max_magnitude
FROM   earthquakes
WHERE  event_type = 'earthquake'
GROUP  BY FLOOR(latitude / 2), FLOOR(longitude / 2);

GRANT SELECT ON v_ai_hotspots TO eq_reader;

-- ---------------------------------------------------------------------
-- 5. APPROXIMATE QUERIES: almost the same answer, much less work on big data
--    (run these two and compare; show in the demo)
-- ---------------------------------------------------------------------
SELECT COUNT(DISTINCT region_id)                                         AS exact_regions,
       APPROX_COUNT_DISTINCT(region_id)                                  AS approx_regions,
       PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY magnitude)           AS exact_p99_magnitude,
       APPROX_PERCENTILE(0.99) WITHIN GROUP (ORDER BY magnitude)         AS approx_p99_magnitude
FROM   earthquakes
WHERE  event_type = 'earthquake';

-- ---------------------------------------------------------------------
-- 6. PARTITION PRUNING: a one-year query reads only that year's partition
--    In the plan, look for "PARTITION RANGE SINGLE"
-- ---------------------------------------------------------------------
EXPLAIN PLAN FOR
SELECT COUNT(*) FROM earthquakes
WHERE  event_time >= TIMESTAMP '2025-01-01 00:00:00'
AND    event_time <  TIMESTAMP '2026-01-01 00:00:00';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PARTITION'));

-- ---------------------------------------------------------------------
-- 7. STATISTICS + PARALLEL QUERY
-- ---------------------------------------------------------------------
-- Statistics let the optimizer choose good plans on large tables
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(USER);

-- Split one big aggregation across several workers
-- (Oracle XE limits the database to 2 CPU threads, so the effect is small here)
SELECT /*+ PARALLEL(e 2) */ region_id, COUNT(*) AS earthquakes
FROM   earthquakes e
GROUP  BY region_id
ORDER  BY earthquakes DESC
FETCH FIRST 5 ROWS ONLY;
