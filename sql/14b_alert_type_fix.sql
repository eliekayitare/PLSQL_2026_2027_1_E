-- 14b_alert_type_fix.sql  (run in the wildlife connection, with F5)
-- The RISK_ALERTS table only accepts the alert types listed in its check
-- constraint CK_ALERTS_TYPE. The new briefing type PREFLIGHT_HIGH was not in
-- the list, so the HIGH briefing could not save its alert (ORA-02290).
-- Fix: replace the constraint with one that lists every type the system uses.

-- 1. See which types are already in the table (all must be in the new list)
SELECT alert_type, COUNT(*) FROM risk_alerts GROUP BY alert_type;

-- 2. Replace the list
ALTER TABLE risk_alerts DROP CONSTRAINT ck_alerts_type;

ALTER TABLE risk_alerts ADD CONSTRAINT ck_alerts_type
    CHECK (alert_type IN ('HIGH_RISK_AIRPORT',   -- trigger 3, rule 6
                          'FORECAST_HIGH',       -- pkg_predict
                          'WATCHLIST_SPECIES',   -- trigger 8, watchlist
                          'PREFLIGHT_HIGH'));    -- pkg_briefing

-- 3. Test again: should end with the HIGH advice and no error
-- SET SERVEROUTPUT ON
-- EXEC pkg_briefing.preflight(4, 'KSMF', DATE '2026-12-15');
-- SELECT alert_type, message FROM risk_alerts ORDER BY alert_id DESC FETCH FIRST 1 ROWS ONLY;
