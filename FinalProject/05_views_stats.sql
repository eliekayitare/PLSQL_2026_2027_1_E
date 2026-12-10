/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 05_views_stats.sql
  Purpose : Views that answer the 5 proposal questions, and pkg_stats
            which calculates the youth unemployment rate of a district
  Run as  : youth_jobs

  Youth  = people aged 16 to 30 (NISR definition)
  Rate   = unemployed youth / youth in the labour force (employed + unemployed) x 100
  Every person has a survey weight = how many real Rwandans that person represents,
  so rates are calculated with SUM(survey_weight), the same way NISR does it.
*/

SET SERVEROUTPUT ON

CREATE OR REPLACE VIEW v_district_youth_stats AS
SELECT d.district_id,
       d.district_name,
       p.province_name,
       COUNT(*) AS youth_in_sample,
       SUM(CASE WHEN x.labour_status = 'Unemployed' THEN 1 ELSE 0 END) AS unemployed_in_sample,
       ROUND(SUM(x.survey_weight)) AS youth_labour_force,
       ROUND(SUM(CASE WHEN x.labour_status = 'Unemployed' THEN x.survey_weight ELSE 0 END)) AS youth_unemployed,
       ROUND(100 * SUM(CASE WHEN x.labour_status = 'Unemployed' THEN x.survey_weight ELSE 0 END)
             / SUM(x.survey_weight), 1) AS youth_unemp_rate
FROM persons x
JOIN districts d ON d.district_id = x.district_id
JOIN provinces p ON p.province_id = d.province_id
WHERE x.age BETWEEN 16 AND 30
  AND x.labour_status IN ('Employed', 'Unemployed')
GROUP BY d.district_id, d.district_name, p.province_name;

CREATE OR REPLACE VIEW v_unemp_by_education AS
SELECT e.education_name,
       ROUND(SUM(x.survey_weight)) AS youth_labour_force,
       ROUND(100 * SUM(CASE WHEN x.labour_status = 'Unemployed' THEN x.survey_weight ELSE 0 END)
             / SUM(x.survey_weight), 1) AS youth_unemp_rate
FROM persons x
JOIN education_levels e ON e.education_id = x.education_id
WHERE x.age BETWEEN 16 AND 30
  AND x.labour_status IN ('Employed', 'Unemployed')
GROUP BY e.education_name;

CREATE OR REPLACE VIEW v_unemp_by_sex_province AS
SELECT p.province_name,
       x.sex,
       ROUND(SUM(x.survey_weight)) AS youth_labour_force,
       ROUND(100 * SUM(CASE WHEN x.labour_status = 'Unemployed' THEN x.survey_weight ELSE 0 END)
             / SUM(x.survey_weight), 1) AS youth_unemp_rate
FROM persons x
JOIN districts d ON d.district_id = x.district_id
JOIN provinces p ON p.province_id = d.province_id
WHERE x.age BETWEEN 16 AND 30
  AND x.labour_status IN ('Employed', 'Unemployed')
GROUP BY p.province_name, x.sex;

CREATE OR REPLACE VIEW v_youth_occupations AS
SELECT o.occupation_name,
       COUNT(*) AS youth_in_sample,
       ROUND(SUM(x.survey_weight)) AS employed_youth,
       ROUND(AVG(x.usual_hours), 1) AS avg_week_hours
FROM persons x
JOIN occupations o ON o.occupation_id = x.occupation_id
WHERE x.age BETWEEN 16 AND 30
  AND x.labour_status = 'Employed'
GROUP BY o.occupation_name;

CREATE OR REPLACE VIEW v_districts_without_program AS
SELECT s.district_name,
       s.province_name,
       s.youth_unemp_rate,
       s.youth_unemployed
FROM v_district_youth_stats s
WHERE NOT EXISTS (SELECT 1
                  FROM training_programs t
                  WHERE t.district_id = s.district_id
                    AND t.status IN ('OPEN', 'FULL'));

CREATE OR REPLACE PACKAGE pkg_stats AS
  FUNCTION get_youth_rate (p_district_id NUMBER) RETURN NUMBER;
  FUNCTION get_district_id (p_district_name VARCHAR2) RETURN NUMBER;
  PROCEDURE save_year_stats;
END pkg_stats;
/

CREATE OR REPLACE PACKAGE BODY pkg_stats AS

  FUNCTION get_youth_rate (p_district_id NUMBER) RETURN NUMBER IS
    v_rate NUMBER;
  BEGIN
    SELECT youth_unemp_rate INTO v_rate
    FROM v_district_youth_stats
    WHERE district_id = p_district_id;
    RETURN v_rate;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 0;
  END get_youth_rate;

  FUNCTION get_district_id (p_district_name VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    SELECT district_id INTO v_id
    FROM districts
    WHERE UPPER(district_name) = UPPER(TRIM(p_district_name));
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20010, 'District ' || p_district_name || ' does not exist.');
  END get_district_id;

  PROCEDURE save_year_stats IS
  BEGIN
    DELETE FROM district_year_stats WHERE survey_year = 2023;
    INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
    SELECT district_id, 2023, youth_labour_force, youth_unemployed, youth_unemp_rate
    FROM v_district_youth_stats;
    DBMS_OUTPUT.PUT_LINE('Saved 2023 youth unemployment for ' || SQL%ROWCOUNT || ' districts.');
    COMMIT;
  END save_year_stats;

END pkg_stats;
/

EXEC pkg_stats.save_year_stats;

SELECT district_name, province_name, youth_in_sample, youth_unemp_rate
FROM v_district_youth_stats
ORDER BY youth_unemp_rate DESC
FETCH FIRST 5 ROWS ONLY;

SELECT education_name, youth_unemp_rate FROM v_unemp_by_education ORDER BY youth_unemp_rate DESC;
