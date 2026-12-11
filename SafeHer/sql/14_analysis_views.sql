-- ======================================================================================================================
-- SafeHer | 14_analysis_views.sql

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================

-- Base view: every clean violence value with the country and series names

CREATE OR REPLACE VIEW v_violence_values AS
SELECT c.country_code, c.country_name, c.is_region,
       i.series_code, i.series_name, v.year_no, v.value_num
FROM indicator_values v
JOIN countries  c ON c.country_code = v.country_code
JOIN indicators i ON i.series_code  = v.series_code
WHERE i.topic = 'VIOLENCE' AND v.value_num IS NOT NULL;

-- Chart 1 and findings 1-2: Rwanda help-seeking and injuries by survey year

CREATE OR REPLACE VIEW v_rwanda_help_trend AS
SELECT year_no,
       MAX(CASE WHEN series_code = 'SG.VAW.HLPV.NV.ZS' THEN value_num END) AS never_sought_told_no_one,
       MAX(CASE WHEN series_code = 'SG.VAW.HLPV.TD.ZS' THEN value_num END) AS never_sought_told_someone,
       MAX(CASE WHEN series_code = 'SG.VAW.HLPV.ZS'    THEN value_num END) AS sought_help,
       MAX(CASE WHEN series_code = 'SG.VAW.INJR.ZS'    THEN value_num END) AS injured
FROM v_violence_values
WHERE country_name = 'Rwanda'
  AND series_code IN ('SG.VAW.HLPV.NV.ZS', 'SG.VAW.HLPV.TD.ZS', 'SG.VAW.HLPV.ZS', 'SG.VAW.INJR.ZS')
GROUP BY year_no;

-- Chart 2 and finding 3: ranking of countries, lifetime partner violence, women 15+, 2023

CREATE OR REPLACE VIEW v_ipv_ranking AS
SELECT country_name, year_no, value_num AS ipv_lifetime_pct,
       RANK() OVER (ORDER BY value_num DESC) AS rank_highest,
       COUNT(*) OVER () AS countries_ranked
FROM v_violence_values
WHERE series_code = 'SG.VAW.15PL.LT.ME.ZS' AND is_region = 'N';

-- Prediction input: countries with survey history for lifetime partner violence

CREATE OR REPLACE VIEW v_ipve_history AS
SELECT country_code, country_name, year_no, value_num,
       COUNT(*) OVER (PARTITION BY country_code) AS points
FROM v_violence_values
WHERE series_code = 'SG.VAW.IPVE.ZS' AND is_region = 'N';


SELECT * FROM v_rwanda_help_trend ORDER BY year_no;
SELECT * FROM v_ipv_ranking WHERE country_name = 'Rwanda';
SELECT COUNT(DISTINCT country_code) AS countries_with_3_or_more
FROM v_ipve_history WHERE points >= 3;