-- One more view, so questions about shortage reasons can be answered
CREATE OR REPLACE VIEW v_shortage_by_reason AS
SELECT shortage_reason_category,
       COUNT(*)                     AS package_records,
       COUNT(DISTINCT generic_name) AS drugs
FROM shortage_records
GROUP BY shortage_reason_category;

GRANT SELECT ON v_dashboard               TO medtrack_ai;
GRANT SELECT ON v_public_availability     TO medtrack_ai;
GRANT SELECT ON v_stock_alerts            TO medtrack_ai;
GRANT SELECT ON v_stock_shortage_warnings TO medtrack_ai;
GRANT SELECT ON v_shortage_outlook        TO medtrack_ai;
GRANT SELECT ON v_shortage_by_reason      TO medtrack_ai;