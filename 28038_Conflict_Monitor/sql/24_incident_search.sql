-- Run as CONFLICT_MONITOR. Exposes only selected source-backed event fields.
CREATE OR REPLACE VIEW v_incident_details AS
SELECT i.event_id, c.country_name, i.adm_1, i.adm_2,
       i.location_description, i.date_start, i.date_end,
       i.conflict_name, i.side_a, i.side_b, i.violence_type,
       i.deaths_civilians, i.deaths_best, i.deaths_low, i.deaths_high,
       i.source_article
FROM incidents i JOIN countries c ON c.country_id = i.country_id;

GRANT SELECT ON v_incident_details TO conflict_ai_read;

SELECT object_name, status FROM user_objects
WHERE object_name = 'V_INCIDENT_DETAILS';
