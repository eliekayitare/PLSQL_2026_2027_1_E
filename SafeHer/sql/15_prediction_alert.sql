-- ======================================================================================================================
-- SafeHer | 15_prediction_alert.sql
-- PURPOSE: Use the prediction inside the system. A new report from a country whose predicted level (2025) is above
-- the limit creates a HIGH_NEED_REGION alert by itself. The limit is ONE constant in safeher_rules_pkg.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================


CREATE OR REPLACE PACKAGE safeher_rules_pkg AS
  c_high_need_pct     CONSTANT NUMBER        := 40;               
  c_prediction_series CONSTANT VARCHAR2(100) := 'SG.VAW.IPVE.ZS'; 
  c_prediction_year   CONSTANT NUMBER        := 2025;             
END safeher_rules_pkg;
/


ALTER TABLE alerts DROP CONSTRAINT ck_alert_type;
ALTER TABLE alerts ADD CONSTRAINT ck_alert_type
  CHECK (alert_type IN ('URGENT_CASE', 'LATE_TASK', 'CONSENT_WITHDRAWN', 'HIGH_NEED_REGION'));


CREATE OR REPLACE TRIGGER trg_reports_high_need_alert
AFTER INSERT ON reports
FOR EACH ROW
DECLARE
  l_pred NUMBER;
BEGIN
  IF :NEW.country_code IS NOT NULL THEN
    SELECT MAX(predicted_value) INTO l_pred
    FROM predictions
    WHERE country_code = :NEW.country_code
      AND series_code  = safeher_rules_pkg.c_prediction_series
      AND target_year  = safeher_rules_pkg.c_prediction_year;

    IF l_pred IS NOT NULL AND l_pred > safeher_rules_pkg.c_high_need_pct THEN
      INSERT INTO alerts (report_id, alert_type, message)
      VALUES (:NEW.report_id, 'HIGH_NEED_REGION',
              'Case ' || :NEW.case_code || ': predicted level in this country is ' || l_pred ||
              '%, above the limit of ' || safeher_rules_pkg.c_high_need_pct || '%. Respond quickly.');
    END IF;
  END IF;
END;
/