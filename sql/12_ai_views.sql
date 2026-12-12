-- 12_ai_views.sql  "Ask your system": the AI may only read these v_ai_ views.

------------------------------------------------------------------
-- PART A: run in the wildlife_system connection (SYSTEM)
-- A separate read-only user for the AI. It can log in, nothing else.
------------------------------------------------------------------
CREATE USER ai_reader IDENTIFIED BY Reader123;
GRANT CREATE SESSION TO ai_reader;

------------------------------------------------------------------
-- PART B: run in the wildlife connection
-- Small summary views: no user names, no IDs of people, nothing the AI could change.
------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ai_airport_summary AS
SELECT airport_id, airport_name, state,
       COUNT(*)            AS total_strikes,
       SUM(damaging_flag)  AS damaging_strikes,
       MAX(a_flag)         AS risk_flag
FROM  (SELECT f.*, a.risk_flag AS a_flag
       FROM v_strike_facts f JOIN airports a ON a.airport_id = f.airport_id)
GROUP BY airport_id, airport_name, state;

CREATE OR REPLACE VIEW v_ai_monthly_strikes AS
SELECT strike_year, strike_month, airport_id, airport_name, state,
       COUNT(*)           AS strikes,
       SUM(damaging_flag) AS damaging_strikes
FROM   v_strike_facts
GROUP  BY strike_year, strike_month, airport_id, airport_name, state;

CREATE OR REPLACE VIEW v_ai_species_summary AS
SELECT species_name, size_class,
       COUNT(*)                                      AS strikes,
       SUM(damaging_flag)                            AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
GROUP  BY species_name, size_class;

CREATE OR REPLACE VIEW v_ai_phase_summary AS
SELECT phase_name,
       COUNT(*)                                      AS strikes,
       SUM(damaging_flag)                            AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
WHERE  phase_name IS NOT NULL
GROUP  BY phase_name;

CREATE OR REPLACE VIEW v_ai_time_of_day AS
SELECT time_of_day,
       COUNT(*)                                      AS strikes,
       SUM(damaging_flag)                            AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
WHERE  time_of_day IS NOT NULL
GROUP  BY time_of_day;

CREATE OR REPLACE VIEW v_ai_predictions AS
SELECT TO_CHAR(target_month, 'YYYY-MM') AS month_label,
       method,
       predicted_count,
       actual_count
FROM   strike_predictions
WHERE  airport_id IS NULL;

-- The AI user may SELECT from these 6 views and nothing else
GRANT SELECT ON v_ai_airport_summary TO ai_reader;
GRANT SELECT ON v_ai_monthly_strikes TO ai_reader;
GRANT SELECT ON v_ai_species_summary TO ai_reader;
GRANT SELECT ON v_ai_phase_summary   TO ai_reader;
GRANT SELECT ON v_ai_time_of_day     TO ai_reader;
GRANT SELECT ON v_ai_predictions     TO ai_reader;

------------------------------------------------------------------
-- Proof for the demo (connect as ai_reader, or trust these errors):
--   SELECT COUNT(*) FROM wildlife.strikes;          -> ORA-00942 table or view does not exist
--   DELETE FROM wildlife.v_ai_predictions;         -> ORA-01031 insufficient privileges
------------------------------------------------------------------
