DESC countries;
DESC tourism_indicators;
DESC tourism_observations;

CREATE OR REPLACE VIEW vw_tourism_analytics AS
SELECT c.country_code,
       c.country_name,
       i.indicator_code,
       i.indicator_name,
       o.report_year,
       o.observation_value
FROM tourism_observations o
JOIN countries c
    ON o.country_id = c.country_id
JOIN tourism_indicators i
    ON o.indicator_id = i.indicator_id;
    
--Which countries receive the most tourists?    

    SELECT country_name, observation_value AS arrivals
FROM vw_tourism_analytics
WHERE indicator_code = 'ST.INT.ARVL'
AND report_year = 2019
ORDER BY arrivals DESC
FETCH FIRST 10 ROWS ONLY;

--SELECT country_name, observation_value AS revenue

FROM vw_tourism_analytics
WHERE indicator_code = 'ST.INT.RCPT.CD'
AND report_year = 2019
ORDER BY revenue DESC
FETCH FIRST 10 ROWS ONLY;
SELECT country_name, observation_value AS revenue
FROM vw_tourism_analytics
WHERE indicator_code = 'ST.INT.RCPT.CD'
AND report_year = 2019
ORDER BY revenue DESC
FETCH FIRST 10 ROWS ONLY;

--How have tourist arrivals changed in Rwanda?

SELECT report_year, observation_value AS arrivals
FROM vw_tourism_analytics
WHERE country_code = 'RWA'
AND indicator_code = 'ST.INT.ARVL'
ORDER BY report_year;

--Which countries spend the most on international tourism?

SELECT country_name, observation_value AS expenditure
FROM vw_tourism_analytics
WHERE indicator_code = 'ST.INT.XPND.CD'
AND report_year = 2019
ORDER BY expenditure DESC
FETCH FIRST 10 ROWS ONLY;

--How important is tourism to countries' exports?

SELECT country_name,
       ROUND(observation_value, 2) AS export_percentage
FROM vw_tourism_analytics
WHERE indicator_code = 'ST.INT.RCPT.XP.ZS'
AND report_year = 2019
ORDER BY export_percentage DESC
FETCH FIRST 10 ROWS ONLY;