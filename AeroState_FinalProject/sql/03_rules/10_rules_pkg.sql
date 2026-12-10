-- =====================================================================
-- AeroState: 10_rules_pkg.sql   (run as AEROSTATE, BEFORE re-running 06)
-- AEROSTATE_RULES: every business-rule limit lives here as a constant.
-- To change a rule, edit the number, recompile this package, and the
-- trigger that uses it picks up the new value.
-- =====================================================================
CREATE OR REPLACE PACKAGE aerostate_rules AS
  -- A flight arriving this many minutes late (or more) is DELAYED
  c_delayed_minutes CONSTANT NUMBER := 15;

  -- ... and this many (or more) is SEVERE
  c_severe_minutes  CONSTANT NUMBER := 60;

  -- A delay above this many minutes is flagged as an outlier
  c_outlier_minutes CONSTANT NUMBER := 600;
END aerostate_rules;
/
SHOW ERRORS
