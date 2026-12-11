-- =============================================================================
-- OPTIONAL hardening for "Ask Your System" (requirement #9): a database user that can ONLY
-- SELECT from the analytical views. Run the CREATE USER part as SYSTEM, the GRANTs as ENERGY_APP.
-- Then start the web app with:
--     ASSISTANT_ORACLE_USER=assistant_ro  ASSISTANT_ORACLE_PASSWORD=Assistant2026
-- (Not executed automatically by setup_oracle_and_load.py because it needs DBA privileges.)
-- =============================================================================

-- as SYSTEM (container FREEPDB1):
CREATE USER assistant_ro IDENTIFIED BY "Assistant2026";
GRANT CREATE SESSION TO assistant_ro;

-- as ENERGY_APP:
GRANT SELECT ON VW_Q1_HOURLY_BEHAVIOR_PEAKS      TO assistant_ro;
GRANT SELECT ON VW_Q2_HOUSEHOLD_APPLIANCE_IMPACT TO assistant_ro;
GRANT SELECT ON VW_Q3_MONTHLY_SEASONAL_TREND     TO assistant_ro;
GRANT SELECT ON VW_Q4_EOM_FORECAST_COMPARISON    TO assistant_ro;
GRANT SELECT ON VW_Q5_DAILY_SPIKE_OVER_40PCT     TO assistant_ro;
GRANT SELECT ON VW_QA_SYSTEM_OVERVIEW            TO assistant_ro;
GRANT SELECT ON VW_QA_ETL_SUMMARY                TO assistant_ro;
GRANT SELECT ON VW_QA_BUDGET_ALERTS              TO assistant_ro;
GRANT SELECT ON VW_QA_TARIFF_SCHEDULE            TO assistant_ro;
