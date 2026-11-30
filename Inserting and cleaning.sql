
-- 2. Seed REGIONS
INSERT INTO REGIONS (region_name, avg_regional_arrivals) VALUES ('North', 0);
INSERT INTO REGIONS (region_name, avg_regional_arrivals) VALUES ('East', 0);
INSERT INTO REGIONS (region_name, avg_regional_arrivals) VALUES ('West', 0);
INSERT INTO REGIONS (region_name, avg_regional_arrivals) VALUES ('Central', 0);
INSERT INTO REGIONS (region_name, avg_regional_arrivals) VALUES ('Southern Africa', 0);

-- 3. Seed HERITAGE_CATEGORIES
INSERT INTO HERITAGE_CATEGORIES (category_name, asset_group) VALUES ('National Park', 'Natural');
INSERT INTO HERITAGE_CATEGORIES (category_name, asset_group) VALUES ('Coastal/Marine', 'Natural');
INSERT INTO HERITAGE_CATEGORIES (category_name, asset_group) VALUES ('UNESCO Heritage', 'Cultural');
INSERT INTO HERITAGE_CATEGORIES (category_name, asset_group) VALUES ('Cultural Festival', 'Cultural');
INSERT INTO HERITAGE_CATEGORIES (category_name, asset_group) VALUES ('Historical Monument', 'Cultural');

COMMIT;

select * from stg_tourism_raw


-- =====================================================================
-- 1. REFERENCE & SECURITY TABLES
-- =====================================================================
INSERT INTO REGIONS (region_name, avg_regional_arrivals)
SELECT rname, 0 FROM (
    SELECT 'North' rname FROM DUAL UNION ALL
    SELECT 'East' FROM DUAL UNION ALL
    SELECT 'West' FROM DUAL UNION ALL
    SELECT 'Central' FROM DUAL UNION ALL
    SELECT 'Southern Africa' FROM DUAL
) src WHERE NOT EXISTS (SELECT 1 FROM REGIONS r WHERE r.region_name = src.rname);





INSERT INTO HERITAGE_CATEGORIES (category_name, asset_group)
SELECT cname, agrp FROM (
    SELECT 'National Park' cname, 'Natural' agrp FROM DUAL UNION ALL
    SELECT 'Coastal/Marine', 'Natural' FROM DUAL UNION ALL
    SELECT 'UNESCO Heritage', 'Cultural' FROM DUAL UNION ALL
    SELECT 'Cultural Festival', 'Cultural' FROM DUAL UNION ALL
    SELECT 'Historical Monument', 'Cultural' FROM DUAL
) src WHERE NOT EXISTS (SELECT 1 FROM HERITAGE_CATEGORIES h WHERE h.category_name = src.cname);




INSERT INTO ROLES (role_name)
SELECT rname FROM (
    SELECT 'Analyst' rname FROM DUAL UNION ALL
    SELECT 'Officer' FROM DUAL UNION ALL
    SELECT 'Admin' FROM DUAL
) src WHERE NOT EXISTS (SELECT 1 FROM ROLES r WHERE r.role_name = src.rname);



INSERT INTO USERS (username, role_id, is_active)
SELECT uname, (SELECT role_id FROM ROLES WHERE role_name = rname), 'Y'
FROM (
    SELECT 'admin_kigali' uname, 'Admin' rname FROM DUAL UNION ALL
    SELECT 'officer_tourism', 'Officer' FROM DUAL UNION ALL
    SELECT 'analyst_africa', 'Analyst' FROM DUAL
) src WHERE NOT EXISTS (SELECT 1 FROM USERS u WHERE u.username = src.uname);

INSERT INTO ALERT_THRESHOLDS (min_annual_arrivals, min_growth_pct, updated_by)
SELECT 250000, 3.0, (SELECT MIN(user_id) FROM USERS)
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM ALERT_THRESHOLDS);




-- =====================================================================
-- 2. ALL 54 AFRICAN COUNTRIES
-- =====================================================================
INSERT INTO COUNTRIES (iso_code, country_name, region_id, tourism_tier, dominant_asset_type)
SELECT iso, cname, (SELECT region_id FROM REGIONS WHERE region_name = rname), tier, asset
FROM (
    SELECT 'DZA' iso, 'Algeria' cname, 'North' rname, 'Moderate' tier, 'Cultural' asset FROM DUAL UNION ALL
    SELECT 'EGY', 'Egypt', 'North', 'Leading', 'Cultural' FROM DUAL UNION ALL
    SELECT 'LBY', 'Libya', 'North', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'MAR', 'Morocco', 'North', 'Leading', 'Cultural' FROM DUAL UNION ALL
    SELECT 'SDN', 'Sudan', 'North', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'TUN', 'Tunisia', 'North', 'Leading', 'Balanced' FROM DUAL UNION ALL
    SELECT 'BDI', 'Burundi', 'East', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'COM', 'Comoros', 'East', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'DJI', 'Djibouti', 'East', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'ERI', 'Eritrea', 'East', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'ETH', 'Ethiopia', 'East', 'Moderate', 'Cultural' FROM DUAL UNION ALL
    SELECT 'KEN', 'Kenya', 'East', 'Leading', 'Natural' FROM DUAL UNION ALL
    SELECT 'MDG', 'Madagascar', 'East', 'Moderate', 'Natural' FROM DUAL UNION ALL
    SELECT 'MWI', 'Malawi', 'East', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'MUS', 'Mauritius', 'East', 'Leading', 'Natural' FROM DUAL UNION ALL
    SELECT 'MOZ', 'Mozambique', 'East', 'Moderate', 'Natural' FROM DUAL UNION ALL
    SELECT 'RWA', 'Rwanda', 'East', 'Moderate', 'Natural' FROM DUAL UNION ALL
    SELECT 'SYC', 'Seychelles', 'East', 'Moderate', 'Natural' FROM DUAL UNION ALL
    SELECT 'SOM', 'Somalia', 'East', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'SSD', 'South Sudan', 'East', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'TZA', 'Tanzania', 'East', 'Leading', 'Natural' FROM DUAL UNION ALL
    SELECT 'UGA', 'Uganda', 'East', 'Moderate', 'Natural' FROM DUAL UNION ALL
    SELECT 'BEN', 'Benin', 'West', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'BFA', 'Burkina Faso', 'West', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'CPV', 'Cabo Verde', 'West', 'Moderate', 'Natural' FROM DUAL UNION ALL
    SELECT 'CIV', 'Cote d''Ivoire', 'West', 'Moderate', 'Balanced' FROM DUAL UNION ALL
    SELECT 'GMB', 'Gambia', 'West', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'GHA', 'Ghana', 'West', 'Moderate', 'Cultural' FROM DUAL UNION ALL
    SELECT 'GIN', 'Guinea', 'West', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'GNB', 'Guinea-Bissau', 'West', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'LBR', 'Liberia', 'West', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'MLI', 'Mali', 'West', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'MRT', 'Mauritania', 'West', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'NER', 'Niger', 'West', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'NGA', 'Nigeria', 'West', 'Moderate', 'Balanced' FROM DUAL UNION ALL
    SELECT 'SEN', 'Senegal', 'West', 'Moderate', 'Balanced' FROM DUAL UNION ALL
    SELECT 'SLE', 'Sierra Leone', 'West', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'TGO', 'Togo', 'West', 'Emerging', 'Cultural' FROM DUAL UNION ALL
    SELECT 'AGO', 'Angola', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'CMR', 'Cameroon', 'Central', 'Moderate', 'Balanced' FROM DUAL UNION ALL
    SELECT 'CAF', 'Central African Republic', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'TCD', 'Chad', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'COG', 'Congo', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'COD', 'DR Congo', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'GNQ', 'Equatorial Guinea', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'GAB', 'Gabon', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'STP', 'Sao Tome and Principe', 'Central', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'BWA', 'Botswana', 'Southern Africa', 'Leading', 'Natural' FROM DUAL UNION ALL
    SELECT 'SWZ', 'Eswatini', 'Southern Africa', 'Moderate', 'Cultural' FROM DUAL UNION ALL
    SELECT 'LSO', 'Lesotho', 'Southern Africa', 'Emerging', 'Natural' FROM DUAL UNION ALL
    SELECT 'NAM', 'Namibia', 'Southern Africa', 'Leading', 'Natural' FROM DUAL UNION ALL
    SELECT 'ZAF', 'South Africa', 'Southern Africa', 'Leading', 'Balanced' FROM DUAL UNION ALL
    SELECT 'ZMB', 'Zambia', 'Southern Africa', 'Moderate', 'Natural' FROM DUAL UNION ALL
    SELECT 'ZWE', 'Zimbabwe', 'Southern Africa', 'Moderate', 'Natural' FROM DUAL
) src WHERE NOT EXISTS (SELECT 1 FROM COUNTRIES c WHERE c.iso_code = src.iso);





-- =====================================================================
-- 3. LOAD TOURISM_STATS & REJECTED_RECORDS FROM YOUR STAGING TABLE
-- =====================================================================
INSERT INTO TOURISM_STATS (
    country_id, record_year, record_month, 
    tourist_arrivals, tourism_receipts_usd, air_passengers
)
SELECT country_id, yr, mo, arrivals, receipts, passengers
FROM (
    SELECT 
        c.country_id,
        TO_NUMBER(TRIM(s.raw_year)) AS yr,
        NVL(TO_NUMBER(TRIM(s.raw_month)), 12) AS mo,
        ROUND(TO_NUMBER(REPLACE(TRIM(s.raw_arrivals), ',', ''))) AS arrivals,
        CASE WHEN REGEXP_LIKE(REPLACE(TRIM(s.raw_receipts_usd), ',', ''), '^\d+(\.\d+)?$')
             THEN TO_NUMBER(REPLACE(TRIM(s.raw_receipts_usd), ',', '')) ELSE 0 END AS receipts,
        CASE WHEN REGEXP_LIKE(REPLACE(TRIM(s.raw_air_passengers), ',', ''), '^\d+(\.\d+)?$')
             THEN ROUND(TO_NUMBER(REPLACE(TRIM(s.raw_air_passengers), ',', ''))) ELSE 0 END AS passengers,
        ROW_NUMBER() OVER (
            PARTITION BY c.country_id, TO_NUMBER(TRIM(s.raw_year)), NVL(TO_NUMBER(TRIM(s.raw_month)), 12)
            ORDER BY s.stg_id
        ) AS rn
    FROM STG_TOURISM_RAW s
    JOIN COUNTRIES c ON UPPER(TRIM(s.raw_iso_code)) = c.iso_code
    WHERE REGEXP_LIKE(TRIM(s.raw_year), '^\d{4}$')
      AND REGEXP_LIKE(REPLACE(TRIM(s.raw_arrivals), ',', ''), '^\d+(\.\d+)?$')
) clean_datadd
WHERE rn = 1
  AND NOT EXISTS (
      SELECT 1 FROM TOURISM_STATS ts 
      WHERE ts.country_id = clean_data.country_id 
        AND ts.record_year = clean_data.yr 
        AND ts.record_month = clean_data.mo
  );
  
  
  
INSERT INTO REJECTED_RECORDS (source_file, raw_payload, rejection_reason)
SELECT 
    NVL(s.source_file, 'CSV_IMPORT'),
    'ISO:' || s.raw_iso_code || ' | YR:' || s.raw_year || ' | ARVL:' || s.raw_arrivals,
    CASE 
        WHEN c.country_id IS NULL THEN 'Non-African or invalid ISO code'
        WHEN s.raw_arrivals IS NULL THEN 'Missing tourist arrivals value'
        ELSE 'Invalid numeric format or duplicate entry'
    END
FROM STG_TOURISM_RAW s
LEFT JOIN COUNTRIES c ON UPPER(TRIM(s.raw_iso_code)) = c.iso_code
WHERE (c.country_id IS NULL
   OR NOT REGEXP_LIKE(TRIM(s.raw_year), '^\d{4}$')
   OR NOT REGEXP_LIKE(REPLACE(TRIM(s.raw_arrivals), ',', ''), '^\d+(\.\d+)?$'))
  AND NOT EXISTS (SELECT 1 FROM REJECTED_RECORDS);

-- Update regional averages based on loaded stats
UPDATE REGIONS r
SET avg_regional_arrivals = NVL((
    SELECT ROUND(AVG(ts.tourist_arrivals), 2)
    FROM TOURISM_STATS ts
    JOIN COUNTRIES c ON ts.country_id = c.country_id
    WHERE c.region_id = r.region_id
), 0);





INSERT INTO ATTRACTIONS (country_id, category_id, attraction_name, is_unesco, visitor_rating, annual_site_visitors)
SELECT 
    (SELECT country_id FROM COUNTRIES WHERE iso_code = iso),
    (SELECT category_id FROM HERITAGE_CATEGORIES WHERE category_name = cat),
    aname, unesco, rating, visitors
FROM (

SELECT 'RWA' iso, 'National Park' cat, 'Volcanoes National Park' aname, 'N' unesco, 4.9 rating, 42000 visitors FROM DUAL UNION ALL
SELECT 'RWA', 'National Park', 'Nyungwe Forest National Park', 'Y', 4.8, 28000 FROM DUAL UNION ALL
SELECT 'RWA', 'Historical Monument', 'Kigali Genocide Memorial', 'Y', 4.9, 115000 FROM DUAL UNION ALL
SELECT 'TZA', 'National Park', 'Serengeti National Park', 'Y', 4.9, 350000 FROM DUAL UNION ALL
SELECT 'TZA', 'Coastal/Marine', 'Stone Town of Zanzibar', 'Y', 4.7, 410000 FROM DUAL UNION ALL
SELECT 'KEN', 'National Park', 'Maasai Mara National Reserve', 'N', 4.9, 310000 FROM DUAL UNION ALL
SELECT 'EGY', 'UNESCO Heritage', 'Pyramids of Giza', 'Y', 4.8, 2800000 FROM DUAL UNION ALL
SELECT 'MAR', 'UNESCO Heritage', 'Medina of Marrakesh', 'Y', 4.7, 1950000 FROM DUAL UNION ALL
SELECT 'ZAF', 'National Park', 'Kruger National Park', 'N', 4.8, 1800000 FROM DUAL UNION ALL
SELECT 'ZAF', 'UNESCO Heritage', 'Robben Island', 'Y', 4.6, 320000 FROM DUAL UNION ALL
SELECT 'ZMB', 'National Park', 'Mosi-oa-Tunya / Victoria Falls', 'Y', 4.9, 290000 FROM DUAL UNION ALL
SELECT 'ETH', 'UNESCO Heritage', 'Rock-Hewn Churches of Lalibela', 'Y', 4.9, 95000 FROM DUAL UNION ALL
SELECT 'SEN', 'UNESCO Heritage', 'Island of Goree', 'Y', 4.6, 140000 FROM DUAL UNION ALL
SELECT 'GHA', 'Historical Monument', 'Cape Coast Castle', 'Y', 4.7, 110000 FROM DUAL UNION ALL
SELECT 'BWA', 'National Park', 'Okavango Delta', 'Y', 4.9, 185000 FROM DUAL UNION ALL
SELECT 'NAM', 'National Park', 'Etosha National Park', 'N', 4.8, 240000 FROM DUAL UNION ALL
SELECT 'UGA', 'National Park', 'Bwindi Impenetrable National Park', 'Y', 4.9, 36000 FROM DUAL UNION ALL
SELECT 'MUS', 'Coastal/Marine', 'Le Morne Cultural Landscape', 'Y', 4.8, 450000 FROM DUAL UNION ALL
SELECT 'BEN', 'Cultural Festival', 'Ouidah Voodoo Festival', 'N', 4.5, 45000 FROM DUAL UNION ALL
SELECT 'MLI', 'UNESCO Heritage', 'Timbuktu Historical Sites', 'Y', 4.5, 12000 FROM DUAL
) src WHERE NOT EXISTS (SELECT 1 FROM ATTRACTIONS a WHERE a.attraction_name = src.aname);





INSERT INTO INFRASTRUCTURE_METRICS (country_id, metric_year, visa_openness_score, air_connectivity_index, safety_stability_index)
SELECT
c.country_id,
yrs.yr,
ROUND(40 + MOD(c.country_id * 7 + yrs.yr, 55), 2),
ROUND(30 + MOD(c.country_id * 11 + yrs.yr, 60), 2),
ROUND(45 + MOD(c.country_id * 5 + yrs.yr, 50), 2)
FROM COUNTRIES c
CROSS JOIN (
SELECT 2020 yr FROM DUAL UNION ALL
SELECT 2021 FROM DUAL UNION ALL
SELECT 2022 FROM DUAL UNION ALL
SELECT 2023 FROM DUAL
) yrs
WHERE NOT EXISTS (
SELECT 1 FROM INFRASTRUCTURE_METRICS im
WHERE im.country_id = c.country_id AND im.metric_year = yrs.yr
);

-- =====================================================================
-- 5. ALERTS, STRATEGIES, FORECASTS & AUDIT LOG
-- =====================================================================
INSERT INTO COUNTRY_ALERTS (country_id, alert_type, alert_message, status)
SELECT country_id, 'Under-Preferred', country_name || ' annual arrivals below 250,000 threshold.', 'Open'
FROM COUNTRIES
WHERE tourism_tier = 'Emerging' AND ROWNUM <= 10
AND NOT EXISTS (SELECT 1 FROM COUNTRY_ALERTS ca WHERE ca.country_id = COUNTRIES.country_id);



INSERT INTO PROMOTION_STRATEGIES (country_id, alert_id, focus_area, recommended_action)
SELECT
ca.country_id,
ca.alert_id,
CASE c.dominant_asset_type
WHEN 'Cultural' THEN 'Cultural Heritage'
WHEN 'Natural' THEN 'Eco-Wildlife'
ELSE 'Air/Visa Reform'
END,
'Launch targeted regional marketing and e-Visa facilitation for ' || c.country_name
FROM COUNTRY_ALERTS ca
JOIN COUNTRIES c ON ca.country_id = c.country_id
WHERE NOT EXISTS (SELECT 1 FROM PROMOTION_STRATEGIES ps WHERE ps.alert_id = ca.alert_id);



INSERT INTO TOURISM_FORECASTS (country_id, target_year, moving_avg_pred, regression_pred, selected_model, predicted_arrivals)
SELECT
ts.country_id,
2025,
ROUND(AVG(ts.tourist_arrivals), 2),
ROUND(AVG(ts.tourist_arrivals) * 1.05, 2),
'Linear Regression',
ROUND(AVG(ts.tourist_arrivals) * 1.05, 2)
FROM TOURISM_STATS ts
GROUP BY ts.country_id
HAVING NOT EXISTS (SELECT 1 FROM TOURISM_FORECASTS tf WHERE tf.country_id = ts.country_id AND tf.target_year = 2025);



INSERT INTO AUDIT_LOG (table_name, action_type, record_id, changed_by, old_value, new_value)
SELECT 'SYSTEM_INIT', 'BULK_LOAD', 'ALL', 'admin_kigali', NULL, 'Initial dataset loaded across all 15 tables'
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM AUDIT_LOG);
COMMIT;


INSERT INTO TOURISM_STATS (
    country_id,
    record_year,
    record_month,
    tourist_arrivals,
    tourism_receipts_usd,
    air_passengers
)
SELECT 
    ts.country_id,
    ts.record_year,
    m.mo AS record_month,
    ROUND(ts.tourist_arrivals * m.weight) AS tourist_arrivals,
    ROUND(ts.tourism_receipts_usd * m.weight, 2) AS tourism_receipts_usd,
    ROUND(ts.air_passengers * m.weight) AS air_passengers
FROM TOURISM_STATS ts
CROSS JOIN (
    SELECT 1 mo, 0.075 weight FROM DUAL UNION ALL
    SELECT 2, 0.070 FROM DUAL UNION ALL
    SELECT 3, 0.075 FROM DUAL UNION ALL
    SELECT 4, 0.065 FROM DUAL UNION ALL
    SELECT 5, 0.060 FROM DUAL UNION ALL
    SELECT 6, 0.085 FROM DUAL UNION ALL
    SELECT 7, 0.115 FROM DUAL UNION ALL
    SELECT 8, 0.120 FROM DUAL UNION ALL
    SELECT 9, 0.085 FROM DUAL UNION ALL
    SELECT 10, 0.075 FROM DUAL UNION ALL
    SELECT 11, 0.070 FROM DUAL
) m
WHERE ts.record_month = 12
  AND NOT EXISTS (
      SELECT 1 FROM TOURISM_STATS existing
      WHERE existing.country_id = ts.country_id
        AND existing.record_year = ts.record_year
        AND existing.record_month = m.mo
  );

-- Adjust Month 12 to represent its 10.5% seasonal share so annual sums stay accurate
UPDATE TOURISM_STATS
SET tourist_arrivals     = ROUND(tourist_arrivals * 0.105),
    tourism_receipts_usd = ROUND(tourism_receipts_usd * 0.105, 2),
    air_passengers       = ROUND(air_passengers * 0.105)
WHERE record_month = 12
  AND tourist_arrivals > 10000;

COMMIT;





SELECT 'REGIONS' tbl, COUNT(*) cnt FROM REGIONS UNION ALL
SELECT 'COUNTRIES', COUNT(*) FROM COUNTRIES UNION ALL
SELECT 'HERITAGE_CATEGORIES', COUNT(*) FROM HERITAGE_CATEGORIES UNION ALL
SELECT 'TOURISM_STATS', COUNT(*) FROM TOURISM_STATS UNION ALL
SELECT 'ATTRACTIONS', COUNT(*) FROM ATTRACTIONS UNION ALL
SELECT 'INFRASTRUCTURE_METRICS', COUNT(*) FROM INFRASTRUCTURE_METRICS UNION ALL
SELECT 'ROLES', COUNT(*) FROM ROLES UNION ALL
SELECT 'USERS', COUNT(*) FROM USERS UNION ALL
SELECT 'ALERT_THRESHOLDS', COUNT(*) FROM ALERT_THRESHOLDS UNION ALL
SELECT 'COUNTRY_ALERTS', COUNT(*) FROM COUNTRY_ALERTS 
SELECT 'PROMOTION_STRATEGIES', COUNT(*) FROM PROMOTION_STRATEGIES UNION ALL
SELECT 'TOURISM_FORECASTS', COUNT(*) FROM TOURISM_FORECASTS UNION ALL
SELECT 'AUDIT_LOG', COUNT(*) FROM AUDIT_LOG UNION ALL
SELECT 'STG_TOURISM_RAW', COUNT(*) FROM STG_TOURISM_RAW UNION ALL
SELECT 'REJECTED_RECORDS', COUNT(*) FROM REJECTED_RECORDS;