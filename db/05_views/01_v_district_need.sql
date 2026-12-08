-- V_DISTRICT_NEED (Q1): the needs of each district, from VULNERABILITY_ASSESSMENT.
-- Every rate is POPULATION-weighted (weight x household size), like the NISR poverty rate:
-- "share of the people of the district who live in a household with this need".
-- The *_people columns are the same as counts; the allocation (D12) uses them.
-- need_index = the three needs with equal weight (a scenario can weight them differently).
-- Definitions: docs/metrics.md
CREATE OR REPLACE VIEW v_district_need AS
WITH limits AS (
  SELECT MAX(CASE WHEN param_name = 'AFFORDABILITY_THRESHOLD' THEN param_value END) AS afford_threshold
    FROM scenario_parameter WHERE scenario_id IS NULL
), per_household AS (
  SELECT h.location_id,
         h.weight * h.hh_size                        AS people,
         h.weight                                    AS households,
         v.poor_flag, v.health_gap, v.water_gap, v.sanitation_gap,
         GREATEST(v.water_gap, v.sanitation_gap)     AS wash_gap,
         CASE WHEN v.is_catastrophic = 'Y' THEN 1 ELSE 0 END AS catastrophic,
         -- D11: priced out of the Mutuelle when nothing is left after food, or the
         -- contribution is above the threshold share of what is left
         CASE WHEN v.capacity_to_pay_rwf <= 0
                OR v.affordability_ratio > lim.afford_threshold THEN 1 ELSE 0 END AS priced_out
    FROM household h
    JOIN vulnerability_assessment v ON v.household_id = h.household_id
    CROSS JOIN limits lim
)
SELECT d.location_id                                        AS district_id,
       d.location_code                                      AS district_code,
       d.name                                               AS district,
       p.name                                               AS province,
       COUNT(*)                                             AS sample_households,
       ROUND(SUM(ph.households))                            AS households,
       ROUND(SUM(ph.people))                                AS people,
       ROUND(SUM(ph.people * ph.poor_flag))                 AS poor_people,
       ROUND(SUM(ph.people * ph.health_gap))                AS health_gap_people,
       ROUND(SUM(ph.people * ph.wash_gap))                  AS wash_gap_people,
       ROUND(100 * SUM(ph.people * ph.poor_flag)      / SUM(ph.people), 1) AS poor_pct,
       ROUND(100 * SUM(ph.people * ph.health_gap)     / SUM(ph.people), 1) AS health_gap_pct,
       ROUND(100 * SUM(ph.people * ph.water_gap)      / SUM(ph.people), 1) AS water_gap_pct,
       ROUND(100 * SUM(ph.people * ph.sanitation_gap) / SUM(ph.people), 1) AS sanitation_gap_pct,
       ROUND(100 * SUM(ph.people * ph.wash_gap)       / SUM(ph.people), 1) AS wash_gap_pct,
       ROUND(100 * SUM(ph.people * ph.catastrophic)   / SUM(ph.people), 1) AS catastrophic_pct,
       ROUND(100 * SUM(ph.people * ph.priced_out)     / SUM(ph.people), 1) AS priced_out_pct,
       ROUND((SUM(ph.people * ph.poor_flag) + SUM(ph.people * ph.health_gap) + SUM(ph.people * ph.wash_gap))
             / (3 * SUM(ph.people)), 4)                     AS need_index,
       RANK() OVER (ORDER BY (SUM(ph.people * ph.poor_flag) + SUM(ph.people * ph.health_gap)
                              + SUM(ph.people * ph.wash_gap)) / SUM(ph.people) DESC) AS need_rank
  FROM per_household ph
  JOIN location d ON d.location_id = ph.location_id
  JOIN location p ON p.location_id = d.parent_id
 GROUP BY d.location_id, d.location_code, d.name, p.name;

COMMENT ON TABLE v_district_need IS 'Q1: population-weighted needs and need index per district (docs/metrics.md)';
