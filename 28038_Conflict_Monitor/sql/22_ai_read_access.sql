-- First create CONFLICT_AI_READ in XEPDB1 using a private password and grant
-- it CREATE SESSION as SYSTEM. Do not record that password in this script.
-- Run this grant as CONFLICT_MONITOR after V_COUNTRY_YEAR has been created.
GRANT SELECT ON v_country_year TO conflict_ai_read;
GRANT SELECT ON v_location_harm TO conflict_ai_read;
GRANT SELECT ON v_violence_summary TO conflict_ai_read;
GRANT SELECT ON v_regional_alert_summary TO conflict_ai_read;
