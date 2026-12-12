WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

ALTER SESSION SET CONTAINER = XEPDB1;
ALTER SESSION SET CURRENT_SCHEMA = lecturer;

BEGIN
  EXECUTE IMMEDIATE 'CREATE ROLE ai_land_readonly';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1920 THEN RAISE; END IF;
END;
/
GRANT SELECT ON vw_ai_registration_gap_by_district TO ai_land_readonly;
GRANT SELECT ON vw_ai_application_status TO ai_land_readonly;
GRANT SELECT ON vw_ai_right_type_gap TO ai_land_readonly;
GRANT SELECT ON vw_ai_dispute_pressure TO ai_land_readonly;
GRANT SELECT ON vw_ai_prediction TO ai_land_readonly;

-- Create the dedicated AI account outside this file using an environment-provided
-- password, then grant ai_land_readonly to it.
