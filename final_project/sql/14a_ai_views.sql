-- =============================================================
-- Final Project | Phase 14a : ai_views
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : views that the read-only user quake_ai may read
-- =============================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE VIEW v_ai_overview AS
SELECT (SELECT COUNT(*) FROM earthquake_events)                          AS total_events,
       (SELECT TO_CHAR(MIN(event_date), 'YYYY-MM-DD') FROM earthquake_events) AS first_date,
       (SELECT TO_CHAR(MAX(event_date), 'YYYY-MM-DD') FROM earthquake_events) AS last_date,
       (SELECT MAX(magnitude) FROM earthquake_events)                    AS max_magnitude,
       (SELECT ROUND(AVG(magnitude), 2) FROM earthquake_events)          AS avg_magnitude,
       (SELECT COUNT(*) FROM regions)                                    AS total_regions,
       (SELECT COUNT(*) FROM rejected_rows)                              AS rejected_rows,
       (SELECT COUNT(*) FROM alerts WHERE status = 'OPEN')               AS open_alerts
FROM dual;

CREATE OR REPLACE VIEW v_ai_largest_events AS
SELECT usgs_id,
       TO_CHAR(event_date, 'YYYY-MM-DD') AS event_date,
       magnitude, depth_km, location_desc
FROM   earthquake_events
ORDER  BY magnitude DESC, event_date
FETCH FIRST 20 ROWS ONLY;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT a.alert_id, e.usgs_id, l.level_name, e.magnitude, a.status,
       TO_CHAR(a.created_at, 'YYYY-MM-DD HH24:MI') AS created
FROM   alerts a
JOIN   earthquake_events e ON e.event_id = a.event_id
JOIN   alert_levels l      ON l.level_id = a.level_id
ORDER  BY a.created_at DESC
FETCH FIRST 15 ROWS ONLY;

-- The read-only user gets SELECT on these views and nothing else
GRANT SELECT ON v_ai_overview           TO quake_ai;
GRANT SELECT ON v_ai_largest_events     TO quake_ai;
GRANT SELECT ON v_ai_alerts             TO quake_ai;
GRANT SELECT ON v_q1_top_regions        TO quake_ai;
GRANT SELECT ON v_q2_events_per_decade  TO quake_ai;
GRANT SELECT ON v_q3_depth_vs_magnitude TO quake_ai;
GRANT SELECT ON v_q4_activity_by_year   TO quake_ai;
GRANT SELECT ON v_q4_activity_by_month  TO quake_ai;
GRANT SELECT ON v_q5_region_warnings    TO quake_ai;

SELECT * FROM v_ai_overview;