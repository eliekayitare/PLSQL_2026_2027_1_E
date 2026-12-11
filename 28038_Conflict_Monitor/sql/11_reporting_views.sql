-- Reporting views for the approved project questions.
-- Monthly results use each event's recorded start date.
CREATE OR REPLACE VIEW v_country_year AS
SELECT c.country_name, i.event_year, COUNT(*) AS event_count,
       SUM(i.deaths_civilians) AS civilian_deaths
FROM incidents i JOIN countries c ON c.country_id = i.country_id
GROUP BY c.country_name, i.event_year;

CREATE OR REPLACE VIEW v_country_month AS
SELECT c.country_name, TRUNC(i.date_start, 'MM') AS event_month,
       COUNT(*) AS event_count, SUM(i.deaths_civilians) AS civilian_deaths
FROM incidents i JOIN countries c ON c.country_id = i.country_id
GROUP BY c.country_name, TRUNC(i.date_start, 'MM');

CREATE OR REPLACE VIEW v_location_harm AS
SELECT c.country_name, COALESCE(i.adm_1, 'Not recorded') AS region,
       COUNT(*) AS event_count, SUM(i.deaths_civilians) AS civilian_deaths
FROM incidents i JOIN countries c ON c.country_id = i.country_id
GROUP BY c.country_name, COALESCE(i.adm_1, 'Not recorded');

CREATE OR REPLACE VIEW v_violence_summary AS
SELECT c.country_name, i.event_year, i.violence_type,
       COUNT(*) AS event_count, SUM(i.deaths_civilians) AS civilian_deaths
FROM incidents i JOIN countries c ON c.country_id = i.country_id
GROUP BY c.country_name, i.event_year, i.violence_type;

CREATE OR REPLACE VIEW v_alert_summary AS
SELECT a.alert_id, c.country_name, a.alert_month, a.event_count,
       a.threshold_value, a.status, a.created_at
FROM incident_alerts a JOIN countries c ON c.country_id = a.country_id;

SELECT object_name, status FROM user_objects
WHERE object_name IN ('V_COUNTRY_YEAR', 'V_COUNTRY_MONTH', 'V_LOCATION_HARM',
                      'V_VIOLENCE_SUMMARY', 'V_ALERT_SUMMARY')
ORDER BY object_name;
