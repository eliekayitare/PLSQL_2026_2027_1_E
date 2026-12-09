-- Phase 6 migration (run ONCE on the existing database). Decisions D17-D19.
--  1. POVERTY_HISTORY.poverty_line: EICV7 introduced a NEW poverty line. NISR re-modelled
--     EICV5 on it, so EICV5 has two published rates. The two lines are separate series and are
--     never mixed in one calculation.
--  2. POVERTY_FORECAST.is_backtest / actual_rate: a backtest row predicts a round that is
--     already known, and stores the actual rate next to it.
--  3. Parameters: FORECAST_RISE_ALERT becomes FORECAST_STALL_PP_YEAR (D19), and
--     BUDGET_ALERT_SHARE now belongs to trigger T4 (programme funds).
-- DDL commits by itself: if a step fails, fix it and run the remaining steps only.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@migrate/phase6_01_forecast_schema.sql'
SET FEEDBACK ON
PROMPT ----- 1. poverty line
ALTER TABLE poverty_history ADD poverty_line VARCHAR2(8) DEFAULT 'OLD_2014' NOT NULL
  CONSTRAINT chk_poverty_history_line CHECK (poverty_line IN ('OLD_2014', 'NEW_2024'));
ALTER TABLE poverty_history DROP CONSTRAINT uq_poverty_history;
ALTER TABLE poverty_history ADD CONSTRAINT uq_poverty_history UNIQUE (location_id, eicv_round, poverty_line);
PROMPT ----- 2. backtest columns
ALTER TABLE poverty_forecast ADD is_backtest CHAR(1) DEFAULT 'N' NOT NULL
  CONSTRAINT chk_poverty_forecast_bt CHECK (is_backtest IN ('Y', 'N'));
ALTER TABLE poverty_forecast ADD actual_rate NUMBER(5,2)
  CONSTRAINT chk_poverty_forecast_actual CHECK (actual_rate BETWEEN 0 AND 100);
PROMPT ----- 3. parameters
UPDATE scenario_parameter
   SET param_name = 'FORECAST_STALL_PP_YEAR', param_value = 0.5, unit = 'points/year',
       source_note = 'Trigger T6: warn when a district''s forecast poverty falls by less than 0.5 points a year (assumption, D19)'
 WHERE param_name = 'FORECAST_RISE_ALERT' AND scenario_id IS NULL;
UPDATE scenario_parameter
   SET source_note = 'Trigger T4: alert when 90% of a programme''s budget is committed by approved scenarios'
 WHERE param_name = 'BUDGET_ALERT_SHARE' AND scenario_id IS NULL;
COMMIT;
SELECT param_name, param_value, unit FROM scenario_parameter
 WHERE param_name IN ('FORECAST_STALL_PP_YEAR', 'BUDGET_ALERT_SHARE');
EXIT
