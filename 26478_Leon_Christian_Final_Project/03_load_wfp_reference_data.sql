-- Run after Phase 2 has loaded RAW_WFP_PRICES and after the production tables exist.

MERGE INTO markets target
USING (
    SELECT market_id AS wfp_market_id,
           MAX(TRIM(market)) AS name,
           MAX(TRIM(admin2)) AS district,
           MAX(TRIM(admin1)) AS province,
           AVG(latitude) AS latitude,
           AVG(longitude) AS longitude
    FROM raw_wfp_prices
    WHERE market_id IS NOT NULL
      AND TRIM(market) IS NOT NULL
      AND TRIM(admin2) IS NOT NULL
      AND TRIM(admin1) IS NOT NULL
    GROUP BY market_id
) source
ON (target.wfp_market_id = source.wfp_market_id)
WHEN MATCHED THEN
    UPDATE SET target.name = source.name,
               target.district = source.district,
               target.province = source.province,
               target.latitude = source.latitude,
               target.longitude = source.longitude
WHEN NOT MATCHED THEN
    INSERT (wfp_market_id, name, district, province, latitude, longitude)
    VALUES (source.wfp_market_id, source.name, source.district, source.province,
            source.latitude, source.longitude);

MERGE INTO commodities target
USING (
    SELECT UPPER(TRIM(commodity)) AS name,
           MAX(UPPER(TRIM(category))) AS category,
           MAX(UPPER(TRIM(unit))) AS unit_standard
    FROM raw_wfp_prices
    WHERE commodity IS NOT NULL
      AND category IS NOT NULL
      AND unit IS NOT NULL
    GROUP BY UPPER(TRIM(commodity))
) source
ON (UPPER(TRIM(target.name)) = source.name)
WHEN MATCHED THEN
    UPDATE SET target.category = source.category,
               target.unit_standard = source.unit_standard
WHEN NOT MATCHED THEN
    INSERT (name, category, unit_standard)
    VALUES (source.name, source.category, source.unit_standard);

COMMIT;

SELECT COUNT(*) AS mapped_markets
FROM markets
WHERE wfp_market_id IS NOT NULL;

SELECT COUNT(*) AS production_commodities
FROM commodities;
