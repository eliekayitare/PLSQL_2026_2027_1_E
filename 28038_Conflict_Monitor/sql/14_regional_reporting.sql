-- Run as CONFLICT_MONITOR after 13_regional_alerts.sql.
CREATE OR REPLACE VIEW v_regional_alert_summary AS
SELECT a.alert_id, c.country_name, a.region_name, a.alert_month,
       a.event_count, a.baseline_average, a.minimum_events,
       a.baseline_multiplier, a.status, a.created_at
FROM regional_alerts a JOIN countries c ON c.country_id = a.country_id;

-- The package checks the caller's active status and project role for each action.
GRANT EXECUTE ON regional_alert_management TO conflict_analyst;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('V_REGIONAL_ALERT_SUMMARY', 'REGIONAL_ALERT_MANAGEMENT', 'REGIONAL_THRESHOLD_AUDIT_TRG')
ORDER BY object_name, object_type;
