-- 12b_ai_views_fix.sql  Make the AI answers fair: ignore tiny groups and "Unknown".
-- Run in the wildlife connection. The grants stay (CREATE OR REPLACE keeps them).

-- Species: only species with at least 500 strikes (same limit as v_q3_species_damage).
-- Without this, "Horse" (1 strike, 1 damaging) shows a 100% damage rate.
CREATE OR REPLACE VIEW v_ai_species_summary AS
SELECT species_name, size_class,
       COUNT(*)                                      AS strikes,
       SUM(damaging_flag)                            AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
GROUP  BY species_name, size_class
HAVING COUNT(*) >= 500;

-- Flight phase: drop "Unknown" (it says nothing useful) and phases with under 100 strikes.
CREATE OR REPLACE VIEW v_ai_phase_summary AS
SELECT phase_name,
       COUNT(*)                                      AS strikes,
       SUM(damaging_flag)                            AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
WHERE  phase_name IS NOT NULL
AND    UPPER(phase_name) NOT LIKE 'UNKNOWN%'
GROUP  BY phase_name
HAVING COUNT(*) >= 100;

-- Time of day: same idea.
CREATE OR REPLACE VIEW v_ai_time_of_day AS
SELECT time_of_day,
       COUNT(*)                                      AS strikes,
       SUM(damaging_flag)                            AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
WHERE  time_of_day IS NOT NULL
AND    UPPER(time_of_day) NOT LIKE 'UNKNOWN%'
GROUP  BY time_of_day;

-- Check: the top rows should now be real answers
SELECT species_name, strikes, damage_rate_pct FROM v_ai_species_summary
ORDER BY damage_rate_pct DESC FETCH FIRST 3 ROWS ONLY;

SELECT phase_name, strikes, damage_rate_pct FROM v_ai_phase_summary
ORDER BY damage_rate_pct DESC;
