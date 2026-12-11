-- ======================================================================================================================
-- SafeHer | 12_constraints_report.sql
-- PURPOSE: Prove the design exists in Oracle: count primary keys, foreign keys and check constraints per table.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================

SELECT t.table_name,
       SUM(CASE WHEN c.constraint_type = 'P' THEN 1 ELSE 0 END) AS primary_keys,
       SUM(CASE WHEN c.constraint_type = 'R' THEN 1 ELSE 0 END) AS foreign_keys,
       SUM(CASE WHEN c.constraint_type = 'C'
                 AND c.search_condition_vc NOT LIKE '%IS NOT NULL' THEN 1 ELSE 0 END) AS check_constraints,
       SUM(CASE WHEN c.constraint_type = 'U' THEN 1 ELSE 0 END) AS unique_keys
FROM user_tables t
LEFT JOIN user_constraints c ON c.table_name = t.table_name
WHERE t.table_name NOT LIKE 'STG\_%' ESCAPE '\'
GROUP BY t.table_name
ORDER BY t.table_name;