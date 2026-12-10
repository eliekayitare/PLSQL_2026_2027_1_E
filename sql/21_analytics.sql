-- 1. Date range of the data
SELECT MIN(initial_posting_date) AS first_posting, MAX(initial_posting_date) AS last_posting,
       COUNT(DISTINCT generic_name) AS distinct_drugs
FROM shortage_records;

-- 2. New shortage postings per year (distinct drugs)
SELECT TO_CHAR(initial_posting_date, 'YYYY') AS posting_year,
       COUNT(DISTINCT generic_name)          AS drugs_posted,
       COUNT(*)                              AS package_records
FROM shortage_records
GROUP BY TO_CHAR(initial_posting_date, 'YYYY')
ORDER BY 1;

-- 3. New shortage postings per month, last 24 months
SELECT TO_CHAR(initial_posting_date, 'YYYY-MM') AS posting_month,
       COUNT(DISTINCT generic_name)              AS drugs_posted
FROM shortage_records
WHERE initial_posting_date >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -24)
GROUP BY TO_CHAR(initial_posting_date, 'YYYY-MM')
ORDER BY 1;

-- 4. Reasons for shortage
SELECT shortage_reason_category, COUNT(*) AS package_records,
       COUNT(DISTINCT generic_name) AS drugs
FROM shortage_records
GROUP BY shortage_reason_category
ORDER BY 2 DESC;

-- 5. Drugs with the most shortage records
SELECT generic_name, COUNT(*) AS package_records, MAX(status_normalized) AS status_example
FROM shortage_records
GROUP BY generic_name
ORDER BY 2 DESC
FETCH FIRST 10 ROWS ONLY;

-- 6. Therapeutic categories most affected
SELECT therapeutic_categories, COUNT(*) AS package_records
FROM shortage_records
GROUP BY therapeutic_categories
ORDER BY 2 DESC
FETCH FIRST 10 ROWS ONLY;

-- 7. How do the shortages that link to my medicines split by dispensing class?
SELECT m.dispensing_type, COUNT(*) AS shortage_records, COUNT(DISTINCT m.medicine_id) AS medicines
FROM shortage_records s
JOIN medicines m ON m.medicine_id = s.medicine_id
GROUP BY m.dispensing_type
ORDER BY 2 DESC;

-- 8. Shortages of medicines that Rwanda's Order controls
SELECT m.rw_category, COUNT(*) AS shortage_records, COUNT(DISTINCT s.generic_name) AS drugs
FROM shortage_records s
JOIN medicines m ON m.medicine_id = s.medicine_id
WHERE m.rw_category IS NOT NULL
GROUP BY m.rw_category
ORDER BY 2 DESC;

-- 9. Simulated stock of medicines that also have a listed shortage
SELECT COUNT(DISTINCT i.medicine_id) AS stocked_medicines_with_shortage
FROM inventory i
JOIN shortage_records s ON s.medicine_id = i.medicine_id
WHERE s.status_normalized = 'current';