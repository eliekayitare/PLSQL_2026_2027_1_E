--missing values
SELECT COUNT(*) AS total_rows,
       SUM(CASE WHEN productndc IS NULL THEN 1 ELSE 0 END)          AS missing_ndc,
       SUM(CASE WHEN proprietaryname IS NULL THEN 1 ELSE 0 END)     AS missing_name,
       SUM(CASE WHEN nonproprietaryname IS NULL THEN 1 ELSE 0 END)  AS missing_generic,
       SUM(CASE WHEN startmarketingdate IS NULL THEN 1 ELSE 0 END)  AS missing_start_date,
       SUM(CASE WHEN ndc_exclude_flag = 'Y' THEN 1 ELSE 0 END)      AS excluded_flag,
       SUM(CASE WHEN deaschedule IS NOT NULL THEN 1 ELSE 0 END)     AS controlled_drugs
FROM stg_product_ext;

--duplicates
SELECT productid, COUNT(*) AS times_seen
FROM stg_product_ext
GROUP BY productid
HAVING COUNT(*) > 1;
--product types

SELECT producttypename, COUNT(*) AS how_many
FROM stg_product_ext
GROUP BY producttypename
ORDER BY how_many DESC;

--Are all dates in the same 8-digit format
SELECT COUNT(*) AS bad_date_format
FROM stg_product_ext
WHERE startmarketingdate IS NOT NULL
  AND NOT REGEXP_LIKE(startmarketingdate, '^[0-9]{8}$');
  
  SELECT
  (SELECT COUNT(*) FROM stg_package_ext) AS package_rows,
  (SELECT COUNT(*) FROM (SELECT productndc FROM stg_product_ext
                         GROUP BY productndc HAVING COUNT(*) > 1)) AS repeated_ndc_codes,
  (SELECT COUNT(*) FROM stg_product_ext
    WHERE endmarketingdate IS NOT NULL
      AND endmarketingdate < startmarketingdate) AS end_before_start,
  (SELECT COUNT(*) FROM stg_product_ext
    WHERE endmarketingdate IS NOT NULL
      AND TO_DATE(endmarketingdate,'YYYYMMDD') < TRUNC(SYSDATE)) AS already_ended
FROM dual;