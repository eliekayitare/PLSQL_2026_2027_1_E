-- =====================================================================
-- AeroState: 25_ai_user.sql
-- Run ONCE as SYSTEM, connected to the pluggable database XEPDB1,
-- after 22_views.sql and 23_forecast_pkg.sql (the views must exist).
--
-- Creates AEROSTATE_AI, the database account used by the "Ask your
-- system" script (ask/ask_aerostate.py). Requirement 9: the AI may read
-- ONLY views. This account can log in and SELECT from the eight views
-- below and nothing else: no tables, no INSERT/UPDATE/DELETE, no
-- procedures. Even a bug in the script could not change or leak data.
-- =====================================================================
ALTER SESSION SET CONTAINER = XEPDB1;

-- 1. The account (change the password! never commit the real one)
CREATE USER aerostate_ai IDENTIFIED BY "<your_password>";
GRANT CREATE SESSION TO aerostate_ai;

-- 2. SELECT on the views only. A view runs with its owner's rights, so the AI
--    sees the view's rows without any access to the tables behind it.
GRANT SELECT ON aerostate.v_q1_worst_routes       TO aerostate_ai;
GRANT SELECT ON aerostate.v_q2_delay_by_hour      TO aerostate_ai;
GRANT SELECT ON aerostate.v_q2_delay_by_weekday   TO aerostate_ai;
GRANT SELECT ON aerostate.v_q3_delay_causes       TO aerostate_ai;
GRANT SELECT ON aerostate.v_q4_carrier_ontime     TO aerostate_ai;
GRANT SELECT ON aerostate.v_q5_daily_network_rate TO aerostate_ai;
GRANT SELECT ON aerostate.v_forecast_accuracy     TO aerostate_ai;
GRANT SELECT ON aerostate.v_forecast_next         TO aerostate_ai;

-- 3. Check: must list exactly the 8 views, all with privilege SELECT
SELECT table_name, privilege
FROM   dba_tab_privs
WHERE  grantee = 'AEROSTATE_AI'
ORDER  BY table_name;
