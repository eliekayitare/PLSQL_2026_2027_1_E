/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 10_ai_views.sql
  Purpose : Read-only views for the "Ask your system" AI feature.
            The AI connects as AI_READER, which can only SELECT from these v_ai_ views,
            so it can never change data and only sees what the views show.
  Run as  : youth_jobs   (AI_READER must be created first by system, see 00_create_user.sql)
*/

CREATE OR REPLACE VIEW v_ai_district_rates AS
SELECT d.district_name AS district,
       p.province_name AS province,
       s.survey_year   AS year,
       s.youth_unemp_rate AS youth_unemployment_pct,
       s.youth_unemployed AS unemployed_youth,
       s.youth_labour_force AS youth_labour_force
FROM district_year_stats s
JOIN districts d ON d.district_id = s.district_id
JOIN provinces p ON p.province_id = d.province_id;

CREATE OR REPLACE VIEW v_ai_predictions AS
SELECT d.district_name AS district,
       x.target_year   AS year,
       x.method,
       x.predicted_rate AS predicted_youth_unemployment_pct
FROM district_predictions x
JOIN districts d ON d.district_id = x.district_id;

CREATE OR REPLACE VIEW v_ai_education_rates AS
SELECT 2023 AS year,
       education_name AS education_level,
       youth_unemp_rate AS youth_unemployment_pct
FROM v_unemp_by_education;

CREATE OR REPLACE VIEW v_ai_sex_province_rates AS
SELECT 2023 AS year,
       province_name AS province,
       sex,
       youth_unemp_rate AS youth_unemployment_pct
FROM v_unemp_by_sex_province;

CREATE OR REPLACE VIEW v_ai_occupations AS
SELECT 2023 AS year,
       occupation_name AS occupation,
       employed_youth,
       avg_week_hours
FROM v_youth_occupations;

CREATE OR REPLACE VIEW v_ai_programs AS
SELECT t.program_name AS program,
       d.district_name AS district,
       t.total_places,
       t.filled_places,
       t.status,
       t.start_date
FROM training_programs t
JOIN districts d ON d.district_id = t.district_id;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT d.district_name AS district,
       a.alert_type,
       a.message
FROM district_alerts a
JOIN districts d ON d.district_id = a.district_id;

GRANT SELECT ON v_ai_district_rates     TO ai_reader;
GRANT SELECT ON v_ai_predictions        TO ai_reader;
GRANT SELECT ON v_ai_education_rates    TO ai_reader;
GRANT SELECT ON v_ai_sex_province_rates TO ai_reader;
GRANT SELECT ON v_ai_occupations        TO ai_reader;
GRANT SELECT ON v_ai_programs           TO ai_reader;
GRANT SELECT ON v_ai_alerts             TO ai_reader;

SELECT table_name, privilege, grantee
FROM user_tab_privs
WHERE grantee = 'AI_READER'
ORDER BY table_name;
