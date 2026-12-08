-- 1. Whole-word match count
SELECT COUNT(DISTINCT p.productid) AS products_whole_word
FROM stg_product_ext p
JOIN rw_controlled_substances r
  ON REGEXP_LIKE(UPPER(p.substancename),
                 '(^|[^A-Z])' || r.substance_name || '([^A-Z]|$)')
WHERE r.substance_type IN ('NARCOTIC','PSYCHOTROPIC');

-- 2. Top substances again, now with whole-word matching
SELECT r.substance_name, r.rw_category, COUNT(DISTINCT p.productid) AS products
FROM stg_product_ext p
JOIN rw_controlled_substances r
  ON REGEXP_LIKE(UPPER(p.substancename),
                 '(^|[^A-Z])' || r.substance_name || '([^A-Z]|$)')
WHERE r.substance_type IN ('NARCOTIC','PSYCHOTROPIC')
GROUP BY r.substance_name, r.rw_category
ORDER BY products DESC
FETCH FIRST 25 ROWS ONLY;

-- 3. Names the FDA writes differently from Rwanda's list (INN vs US names)
SELECT COUNT(DISTINCT productid) AS products_with_us_names
FROM stg_product_ext
WHERE UPPER(substancename) LIKE '%DEXTROAMPHETAMINE%'
   OR UPPER(substancename) LIKE '%LEVOAMPHETAMINE%';