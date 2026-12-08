-- V_INFRASTRUCTURE_GAP (Q4, first half): where are the most households without a water
-- connection or electricity? Households (weight), the unit that gets connected.
-- Water: not piped into the dwelling or compound (s5cq1 not 1 or 2): no household connection.
-- Electricity: not connected to the grid (grid_electricity = 'N').
-- Definitions: docs/metrics.md
CREATE OR REPLACE VIEW v_infrastructure_gap AS
WITH hh AS (
  SELECT location_id, weight,
         CASE WHEN poverty_status IN ('EXTREME_POOR', 'POOR') THEN 1 ELSE 0 END          AS poor,
         CASE WHEN water_source IN (1, 2) THEN 0 ELSE 1 END                                AS no_water,
         CASE WHEN grid_electricity = 'N' THEN 1 ELSE 0 END                                AS no_grid
    FROM household
)
SELECT d.location_id                                         AS district_id,
       d.name                                                AS district,
       p.name                                                AS province,
       COUNT(*)                                              AS sample_households,
       ROUND(SUM(hh.weight))                                 AS households,
       ROUND(SUM(hh.weight * hh.no_water))                   AS no_water_households,
       ROUND(SUM(hh.weight * hh.no_water * hh.poor))         AS no_water_poor,
       ROUND(100 * SUM(hh.weight * hh.no_water) / SUM(hh.weight), 1) AS no_water_pct,
       ROUND(SUM(hh.weight * hh.no_grid))                    AS no_grid_households,
       ROUND(SUM(hh.weight * hh.no_grid * hh.poor))          AS no_grid_poor,
       ROUND(100 * SUM(hh.weight * hh.no_grid) / SUM(hh.weight), 1)  AS no_grid_pct
  FROM hh
  JOIN location d ON d.location_id = hh.location_id
  JOIN location p ON p.location_id = d.parent_id
 GROUP BY d.location_id, d.name, p.name;

COMMENT ON TABLE v_infrastructure_gap IS 'Q4: households without a water connection or electricity per district';
