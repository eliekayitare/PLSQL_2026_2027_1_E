-- 05_pkg_rules.sql  (run in the wildlife connection)
-- Every business-rule limit lives here, so one can be changed live and recompiled.
CREATE OR REPLACE PACKAGE pkg_rules AS
    -- Rule 3: valid ranges for a strike
    c_max_height_ft      CONSTANT NUMBER := 30000;   -- feet above ground
    c_max_speed_kts      CONSTANT NUMBER := 500;     -- knots

    -- Rule 6: an airport with more strikes than this is flagged HIGH_RISK
    c_high_risk_strikes  CONSTANT NUMBER := 2000;

    -- Prediction: warn when more strikes than this are expected in one month (whole country)
    c_forecast_alert     CONSTANT NUMBER := 2000;
END pkg_rules;
/

-- A switch the triggers read. pkg_load turns it on during the bulk load,
-- so 313,000 rows do not fire per-row triggers (the loader does that work in bulk).
CREATE OR REPLACE PACKAGE pkg_ctl AS
    g_bulk_load BOOLEAN := FALSE;
END pkg_ctl;
/
