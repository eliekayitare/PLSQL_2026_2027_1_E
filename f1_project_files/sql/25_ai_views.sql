CREATE OR REPLACE VIEW v_ai_circuit_collisions AS
SELECT circuit_name, country, races_held, collisions, collision_rate_pct
FROM v_q1_circuit_collisions;

CREATE OR REPLACE VIEW v_ai_constructor_failures AS
SELECT constructor_name, season_year, entries, mechanical_failures, failure_rate_pct
FROM v_q2_constructor_failures;

CREATE OR REPLACE VIEW v_ai_circuit_profile AS
SELECT circuit_name, country, altitude_m, entries, dnfs, dnf_rate_pct
FROM v_q3_circuit_dnf_profile;

CREATE OR REPLACE VIEW v_ai_era_dnf AS
SELECT era, entries, dnfs, dnf_rate_pct, mechanical_rate_pct, collision_rate_pct
FROM v_q4_era_dnf;

CREATE OR REPLACE VIEW v_ai_warnings AS
SELECT target_year, target_round, constructor_name, circuit_name,
       logistic_probability, logistic_risk, moving_avg_probability
FROM v_failure_warnings;

CREATE OR REPLACE VIEW v_ai_circuit_status AS
SELECT name AS circuit_name, country, risk_status, certification_status
FROM circuits;

CREATE OR REPLACE VIEW v_ai_load_summary AS
SELECT source_file, rows_staged, rows_loaded, rows_rejected, rows_flagged
FROM load_log;

CREATE OR REPLACE VIEW v_ai_definitions AS
SELECT 'starter' AS term,
       'A driver who started the race. Status ids 54 and 136 (did not start) are excluded.' AS definition
FROM dual
UNION ALL
SELECT 'collision',
       'A result whose status category is COLLISION (status ids 3, 4, 100 and 125).'
FROM dual
UNION ALL
SELECT 'mechanical failure',
       'A result whose status category is ENGINE, GEARBOX, BRAKES or SUSPENSION.'
FROM dual
UNION ALL
SELECT 'dnf',
       'A starter whose status category is not FINISHED or LAPPED.'
FROM dual
UNION ALL
SELECT 'cause data limit',
       'From the 2023 season the dataset records almost every retirement as the generic status Retired, with no cause. Cause based results use seasons 1950 to 2022 only.'
FROM dual
UNION ALL
SELECT 'speed data limit',
       'Fastest lap speed exists only for seasons 2004 to 2024.'
FROM dual
UNION ALL
SELECT 'risk level',
       'HIGH means a predicted failure probability of at least 1.5 times the 2022 average of 4.1 percent. MEDIUM is at least 0.75 times. LOW is below that.'
FROM dual;

GRANT SELECT ON v_ai_circuit_collisions TO ai_reader;
GRANT SELECT ON v_ai_constructor_failures TO ai_reader;
GRANT SELECT ON v_ai_circuit_profile TO ai_reader;
GRANT SELECT ON v_ai_era_dnf TO ai_reader;
GRANT SELECT ON v_ai_warnings TO ai_reader;
GRANT SELECT ON v_ai_circuit_status TO ai_reader;
GRANT SELECT ON v_ai_load_summary TO ai_reader;
GRANT SELECT ON v_ai_definitions TO ai_reader;

SELECT object_name, status
FROM user_objects
WHERE object_name LIKE 'V\_AI\_%' ESCAPE '\'
ORDER BY object_name;

SELECT table_name, privilege
FROM user_tab_privs_made
WHERE grantee = 'AI_READER'
ORDER BY table_name;
