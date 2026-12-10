-- =====================================================================
-- AeroState: 10_rules_pkg.sql
-- AEROSTATE_RULES: every business-rule limit lives here as a constant.
-- To change a rule, edit the number, recompile this package, and the
-- trigger that uses it picks up the new value.
-- =====================================================================
-- This package has no body on purpose: it only holds constants. A trigger or
-- procedure that uses one is recompiled automatically when its value changes.
CREATE OR REPLACE PACKAGE aerostate_rules AS
  -- A flight arriving this many minutes late (or more) is DELAYED
  c_delayed_minutes CONSTANT NUMBER := 15;

  -- ... and this many (or more) is SEVERE
  c_severe_minutes  CONSTANT NUMBER := 60;

  -- A delay above this many minutes is flagged as an outlier
  c_outlier_minutes CONSTANT NUMBER := 600;

  -- Default alert limits, used for every route that has no row of its own in
  -- RISK_THRESHOLDS. An alert is raised when, on one day, a route has at least
  -- c_default_min_flights flights and MORE than c_default_max_delay_rate percent
  -- of them are delayed. (The minimum avoids alerts from 1 or 2 flights.)
  c_default_max_delay_rate CONSTANT NUMBER := 40;
  c_default_min_flights    CONSTANT NUMBER := 20;
END aerostate_rules;
/
SHOW ERRORS
