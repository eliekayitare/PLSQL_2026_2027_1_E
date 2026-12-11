-- Run after loading incidents and committing the result.
SELECT COUNT(*) AS loaded_rows FROM incidents;
SELECT COUNT(*) AS rejected_rows FROM incident_load_rejections;

SELECT SUBSTR(c.country_name, 1, 30) AS country, COUNT(*) AS event_count
FROM incidents i JOIN countries c ON c.country_id = i.country_id
GROUP BY c.country_name ORDER BY c.country_name;

SELECT COUNT(*) AS missing_from_incidents
FROM ged_staging s
WHERE NOT EXISTS (SELECT 1 FROM incidents i WHERE i.event_id = TO_NUMBER(s.source_event_id));

SELECT COUNT(*) AS missing_from_staging
FROM incidents i
WHERE NOT EXISTS (SELECT 1 FROM ged_staging s WHERE TO_NUMBER(s.source_event_id) = i.event_id);
