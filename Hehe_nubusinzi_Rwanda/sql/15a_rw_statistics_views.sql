-- Run as HEHE_RW_PROJECT with F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

-- Common age range for male/female comparisons.
CREATE OR REPLACE VIEW vw_rw_district_stats AS
SELECT s.survey_id, d.district_id, d.district_name,
       s.sample_size, ROUND(s.prevalence, 2) AS sample_percent
FROM district_summary s JOIN districts d ON s.district_id = d.district_id
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_rw_age_stats AS
SELECT survey_id, age_group, COUNT(*) AS sample_size,
       SUM(drinker) AS drinkers,
       ROUND(100 * AVG(drinker), 2) AS sample_percent
FROM (
    SELECT r.survey_id,
           CASE WHEN r.age < 20 THEN '15-19'
                WHEN r.age < 30 THEN '20-29'
                WHEN r.age < 40 THEN '30-39'
                ELSE '40-49' END AS age_group,
           CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END AS drinker
    FROM respondents r JOIN alcohol_responses a
        ON r.respondent_id = a.respondent_id
    WHERE r.age BETWEEN 15 AND 49
)
GROUP BY survey_id, age_group
WITH READ ONLY;

-- Sex-specific weighted estimates; do not pool male and female weights.
CREATE OR REPLACE VIEW vw_rw_gender_stats AS
SELECT r.survey_id, d.district_id, d.district_name, r.gender,
       COUNT(*) AS sample_size,
       SUM(CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END) AS drinkers,
       ROUND(100 * SUM(CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END) / COUNT(*), 2) AS sample_percent,
       ROUND(100 * SUM(CASE WHEN a.consumption_status = 'PAST_MONTH' THEN r.survey_weight ELSE 0 END) / SUM(r.survey_weight), 2) AS weighted_percent
FROM respondents r JOIN alcohol_responses a ON r.respondent_id = a.respondent_id
JOIN districts d ON r.district_id = d.district_id
WHERE r.age BETWEEN 15 AND 49
GROUP BY r.survey_id, d.district_id, d.district_name, r.gender
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_rw_residence_stats AS
SELECT r.survey_id, r.residence_type, COUNT(*) AS sample_size,
       SUM(CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END) AS drinkers,
       ROUND(100 * SUM(CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END) / COUNT(*), 2) AS sample_percent
FROM respondents r JOIN alcohol_responses a ON r.respondent_id = a.respondent_id
WHERE r.age BETWEEN 15 AND 49
GROUP BY r.survey_id, r.residence_type
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_rw_history_stats AS
SELECT observation_year, consumption_value
FROM alcohol_history
WITH READ ONLY;

SELECT view_name FROM user_views WHERE view_name IN
('VW_RW_DISTRICT_STATS','VW_RW_AGE_STATS','VW_RW_GENDER_STATS',
 'VW_RW_RESIDENCE_STATS','VW_RW_HISTORY_STATS') ORDER BY view_name;
SELECT * FROM vw_rw_district_stats ORDER BY sample_percent DESC FETCH FIRST 5 ROWS ONLY;
SELECT * FROM vw_rw_age_stats ORDER BY age_group;
SELECT * FROM vw_rw_gender_stats WHERE district_name = 'Gasabo' ORDER BY gender;
SELECT * FROM vw_rw_residence_stats ORDER BY residence_type;
SELECT * FROM vw_rw_history_stats ORDER BY observation_year;
