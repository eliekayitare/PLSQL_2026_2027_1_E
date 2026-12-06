-- Business Inventory Management System
-- Feature: Automatic Reorder Alert
-- Reorder level: 5 items

CREATE OR REPLACE VIEW REORDER_ALERT_VIEW AS
SELECT
    PRODUCT_ID,
    PRODUCT_NAME,
    QUANTITY,
    CASE
        WHEN QUANTITY <= 5 THEN 'REORDER REQUIRED'
        ELSE 'STOCK SUFFICIENT'
    END AS REORDER_STATUS
FROM PRODUCTS;

-- Test the reorder alert view
SELECT *
FROM REORDER_ALERT_VIEW
ORDER BY QUANTITY ASC;