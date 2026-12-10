-- Run as HEHE_RW_PROJECT with F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

-- Keep male and female survey weights separate.
CREATE OR REPLACE VIEW vw_rw_weighted_stats AS
SELECT survey_id, gender, group_type, group_name,
       COUNT(*) AS sample_size,
       SUM(drinker) AS drinkers,
       ROUND(100 * SUM(drinker * survey_weight) /
             NULLIF(SUM(survey_weight), 0), 2) AS weighted_percent
FROM (
    SELECT survey_id, gender, survey_weight, drinker,
           'NATIONAL' AS group_type, 'All' AS group_name
    FROM (
        SELECT r.survey_id, r.gender, r.survey_weight,
               CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END AS drinker
        FROM respondents r JOIN alcohol_responses a ON r.respondent_id = a.respondent_id
        WHERE r.age BETWEEN 15 AND 49
    )
    UNION ALL
    SELECT r.survey_id, r.gender, r.survey_weight,
           CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END,
           'AGE', CASE WHEN r.age < 20 THEN '15-19'
                       WHEN r.age < 30 THEN '20-29'
                       WHEN r.age < 40 THEN '30-39'
                       ELSE '40-49' END
    FROM respondents r JOIN alcohol_responses a ON r.respondent_id = a.respondent_id
    WHERE r.age BETWEEN 15 AND 49
    UNION ALL
    SELECT r.survey_id, r.gender, r.survey_weight,
           CASE WHEN a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END,
           'RESIDENCE', r.residence_type
    FROM respondents r JOIN alcohol_responses a ON r.respondent_id = a.respondent_id
    WHERE r.age BETWEEN 15 AND 49
)
GROUP BY survey_id, gender, group_type, group_name
WITH READ ONLY;

SELECT * FROM vw_rw_weighted_stats
ORDER BY group_type, group_name, gender;

SELECT SUM(sample_size) AS total_sample, SUM(drinkers) AS total_drinkers
FROM vw_rw_weighted_stats WHERE group_type = 'NATIONAL';

SELECT COUNT(*) AS district_gender_groups FROM vw_rw_gender_stats;
