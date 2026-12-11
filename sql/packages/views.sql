
-- Views = saved queries that look like tables.
--   v_loss_detail  one row per farmer-crop loss, with names
--   v_q1 ... v_q5  one view per analysis question (EDA, Tableau)
--   v_ai_*         the ONLY views the AI chatbot may read
-- Paddy rice is about 90% of all loss, so every answer comes
-- twice: scope = 'All crops' and scope = 'Without paddy rice'.
-- Survey losses with every name added (app rows not included)
CREATE OR REPLACE VIEW v_loss_detail AS
SELECT l.loss_id, h.record_id, p.province_name, d.district_name,
       cc.category_name, c.crop_name,
       CASE WHEN c.crop_name = 'Paddy rice' THEN 'Y' ELSE 'N' END AS is_rice,
       h.crop_harvest_kg, l.total_loss_kg,
       l.transport_kg, l.storage_kg, l.processing_kg,
       l.packaging_kg, l.sales_kg, l.harvesting_kg
FROM   loss_records l
JOIN   harvest_records h  ON h.record_id   = l.record_id
JOIN   districts d        ON d.district_id = h.district_id
JOIN   provinces p        ON p.province_id = d.province_id
JOIN   crops c            ON c.crop_id     = h.crop_id
JOIN   crop_categories cc ON cc.category_id = c.category_id
WHERE  h.entered_by IS NULL;

-- The same rows twice: with and without paddy rice
CREATE OR REPLACE VIEW v_loss_scoped AS
-- CAST(... AS VARCHAR2) stops Oracle padding 'All crops' with spaces
SELECT CAST('All crops' AS VARCHAR2(20)) AS scope, v.* FROM v_loss_detail v
UNION ALL
SELECT CAST('Without paddy rice' AS VARCHAR2(20)), v.*
FROM   v_loss_detail v WHERE v.is_rice = 'N';

-- Q1: Which crop categories lose the most?
CREATE OR REPLACE VIEW v_q1_category AS
SELECT scope, category_name,
       COUNT(*)                                     AS records,
       COUNT(CASE WHEN total_loss_kg > 0 THEN 1 END) AS records_with_loss,
       SUM(total_loss_kg)                           AS loss_kg,
       SUM(crop_harvest_kg)                         AS harvest_kg,
       -- share of all loss in this scope (adds up to 100)
       ROUND(SUM(total_loss_kg) * 100
             / SUM(SUM(total_loss_kg)) OVER (PARTITION BY scope), 2) AS share_pct,
       ROUND(SUM(total_loss_kg) * 100 / NULLIF(SUM(crop_harvest_kg), 0), 3)
                                                    AS loss_pct_of_harvest
FROM   v_loss_scoped
GROUP  BY scope, category_name;

-- Q2: Which crops lose the most?
CREATE OR REPLACE VIEW v_q2_crop AS
SELECT scope, crop_name, category_name,
       COUNT(*)                                     AS records,
       COUNT(CASE WHEN total_loss_kg > 0 THEN 1 END) AS records_with_loss,
       SUM(total_loss_kg)                           AS loss_kg,
       SUM(crop_harvest_kg)                         AS harvest_kg,
       ROUND(SUM(total_loss_kg) * 100
             / SUM(SUM(total_loss_kg)) OVER (PARTITION BY scope), 2) AS share_pct,
       ROUND(SUM(total_loss_kg) * 100 / NULLIF(SUM(crop_harvest_kg), 0), 3)
                                                    AS loss_pct_of_harvest
FROM   v_loss_scoped
GROUP  BY scope, crop_name, category_name;

-- Q3: Where (province, district) is the most lost?
CREATE OR REPLACE VIEW v_q3_province AS
SELECT scope, province_name,
       COUNT(*)                                     AS records,
       COUNT(CASE WHEN total_loss_kg > 0 THEN 1 END) AS records_with_loss,
       SUM(total_loss_kg)                           AS loss_kg,
       SUM(crop_harvest_kg)                         AS harvest_kg,
       ROUND(SUM(total_loss_kg) * 100
             / SUM(SUM(total_loss_kg)) OVER (PARTITION BY scope), 2) AS share_pct,
       ROUND(SUM(total_loss_kg) * 100 / NULLIF(SUM(crop_harvest_kg), 0), 3)
                                                    AS loss_pct_of_harvest
FROM   v_loss_scoped
GROUP  BY scope, province_name;

CREATE OR REPLACE VIEW v_q3_district AS
SELECT scope, district_name, province_name,
       COUNT(*)                                     AS records,
       COUNT(CASE WHEN total_loss_kg > 0 THEN 1 END) AS records_with_loss,
       SUM(total_loss_kg)                           AS loss_kg,
       SUM(crop_harvest_kg)                         AS harvest_kg,
       ROUND(SUM(total_loss_kg) * 100
             / SUM(SUM(total_loss_kg)) OVER (PARTITION BY scope), 2) AS share_pct,
       ROUND(SUM(total_loss_kg) * 100 / NULLIF(SUM(crop_harvest_kg), 0), 3)
                                                    AS loss_pct_of_harvest
FROM   v_loss_scoped
GROUP  BY scope, district_name, province_name;

-- Q4: At which stage is food lost? (one row per stage)
--     Harvesting happens in the field: it is NOT in the total.
CREATE OR REPLACE VIEW v_q4_stage AS
SELECT scope, CAST('Transport' AS VARCHAR2(20)) AS stage,
       SUM(transport_kg) AS loss_kg,
       COUNT(CASE WHEN transport_kg > 0 THEN 1 END) AS records_reporting,
       CAST('Yes' AS VARCHAR2(3)) AS in_total_loss
FROM v_loss_scoped GROUP BY scope
UNION ALL
SELECT scope, 'Storage', SUM(storage_kg),
       COUNT(CASE WHEN storage_kg > 0 THEN 1 END), 'Yes'
FROM v_loss_scoped GROUP BY scope
UNION ALL
SELECT scope, 'Processing', SUM(processing_kg),
       COUNT(CASE WHEN processing_kg > 0 THEN 1 END), 'Yes'
FROM v_loss_scoped GROUP BY scope
UNION ALL
SELECT scope, 'Packaging', SUM(packaging_kg),
       COUNT(CASE WHEN packaging_kg > 0 THEN 1 END), 'Yes'
FROM v_loss_scoped GROUP BY scope
UNION ALL
SELECT scope, 'Sales', SUM(sales_kg),
       COUNT(CASE WHEN sales_kg > 0 THEN 1 END), 'Yes'
FROM v_loss_scoped GROUP BY scope
UNION ALL
SELECT scope, 'Harvesting', SUM(harvesting_kg),
       COUNT(CASE WHEN harvesting_kg > 0 THEN 1 END), 'No'
FROM v_loss_scoped GROUP BY scope;

-- Q5: How much of the harvest is lost overall?
CREATE OR REPLACE VIEW v_q5_overview AS
SELECT scope,
       COUNT(*)                                     AS records,
       COUNT(CASE WHEN total_loss_kg > 0 THEN 1 END) AS records_with_loss,
       ROUND(COUNT(CASE WHEN total_loss_kg > 0 THEN 1 END) * 100 / COUNT(*), 2)
                                                    AS pct_records_with_loss,
       SUM(total_loss_kg)                           AS total_loss_kg,
       SUM(crop_harvest_kg)                         AS total_harvest_kg,
       ROUND(SUM(total_loss_kg) * 100 / NULLIF(SUM(crop_harvest_kg), 0), 3)
                                                    AS loss_pct_of_harvest
FROM   v_loss_scoped
GROUP  BY scope;

-- ---- Views for the AI chatbot (totals only, no farmers) -------
CREATE OR REPLACE VIEW v_ai_overview AS SELECT * FROM v_q5_overview;
CREATE OR REPLACE VIEW v_ai_category AS SELECT * FROM v_q1_category;
CREATE OR REPLACE VIEW v_ai_crop     AS SELECT * FROM v_q2_crop;
CREATE OR REPLACE VIEW v_ai_province AS SELECT * FROM v_q3_province;
CREATE OR REPLACE VIEW v_ai_district AS SELECT * FROM v_q3_district;
CREATE OR REPLACE VIEW v_ai_stage    AS SELECT * FROM v_q4_stage;

-- Check: the overview
SELECT * FROM v_q5_overview;
