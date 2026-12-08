-- V_SCENARIO_ALLOCATION (Q2): one row per scenario and district, the three budget lines side
-- by side. Used to compare scenarios (run_scenarios.sql) and, later, by the CLI and auditors.
CREATE OR REPLACE VIEW v_scenario_allocation AS
SELECT s.scenario_id,
       s.name,
       s.version_no,
       s.status,
       d.location_id                                                     AS district_id,
       d.name                                                            AS district,
       MAX(a.need_share)                                                 AS need_share,
       SUM(CASE WHEN a.service_group = 'HEALTH'    THEN a.amount_rwf END) AS health_rwf,
       SUM(CASE WHEN a.service_group = 'EDUCATION' THEN a.amount_rwf END) AS education_rwf,
       SUM(CASE WHEN a.service_group = 'WATER'     THEN a.amount_rwf END) AS water_rwf,
       SUM(a.amount_rwf)                                                 AS total_rwf
  FROM policy_scenario s
  JOIN scenario_allocation a ON a.scenario_id = s.scenario_id
  JOIN location d            ON d.location_id = a.location_id
 GROUP BY s.scenario_id, s.name, s.version_no, s.status, d.location_id, d.name;

COMMENT ON TABLE v_scenario_allocation IS 'Q2: district amounts per scenario, health/education/water side by side';
