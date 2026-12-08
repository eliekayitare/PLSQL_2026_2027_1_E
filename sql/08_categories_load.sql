INSERT INTO categories (category_name, description, created_at)
SELECT DISTINCT producttypename, 'FDA product type', SYSTIMESTAMP
FROM stg_product_ext
WHERE producttypename IS NOT NULL
  AND producttypename NOT IN (SELECT category_name FROM categories);
COMMIT;

SELECT category_id, category_name FROM categories ORDER BY 1;