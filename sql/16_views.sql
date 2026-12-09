-- Patients see availability and prescription rules, never quantities or batches
CREATE OR REPLACE VIEW v_public_availability AS
SELECT m.brand_name,
       m.generic_name,
       m.dosage_form,
       m.dispensing_type,
       CASE WHEN m.dispensing_type = 'OTC' THEN 'No' ELSE 'Yes' END AS needs_prescription,
       p.pharmacy_name,
       p.district,
       CASE WHEN NVL(SUM(CASE WHEN i.expiry_date >= TRUNC(SYSDATE)
                              THEN i.quantity_on_hand END), 0) = 0 THEN 'OUT OF STOCK'
            WHEN SUM(CASE WHEN i.expiry_date >= TRUNC(SYSDATE)
                          THEN i.quantity_on_hand END) <= MAX(i.min_level) THEN 'LOW'
            ELSE 'AVAILABLE' END AS availability
FROM inventory i
JOIN medicines m ON m.medicine_id = i.medicine_id
JOIN pharmacies p ON p.pharmacy_id = i.pharmacy_id
WHERE m.dispensing_type <> 'PROHIBITED'
  AND p.status = 'ACTIVE'
GROUP BY m.brand_name, m.generic_name, m.dosage_form, m.dispensing_type,
         p.pharmacy_name, p.district;

-- Staff and officers: every stock row that needs attention
CREATE OR REPLACE VIEW v_stock_alerts AS
SELECT p.pharmacy_name,
       m.brand_name,
       m.dispensing_type,
       i.batch_no,
       i.quantity_on_hand,
       i.min_level,
       i.expiry_date,
       CASE WHEN i.expiry_date < TRUNC(SYSDATE)        THEN 'EXPIRED'
            WHEN i.expiry_date <= TRUNC(SYSDATE) + 90  THEN 'EXPIRING WITHIN 90 DAYS'
            WHEN i.quantity_on_hand = 0                THEN 'OUT OF STOCK'
            ELSE 'LOW STOCK' END AS alert_type,
       i.is_simulated
FROM inventory i
JOIN medicines m  ON m.medicine_id = i.medicine_id
JOIN pharmacies p ON p.pharmacy_id = i.pharmacy_id
WHERE i.expiry_date <= TRUNC(SYSDATE) + 90
   OR i.quantity_on_hand <= i.min_level;

-- Dashboard: one row of headline numbers
CREATE OR REPLACE VIEW v_dashboard AS
SELECT (SELECT COUNT(*) FROM medicines)                                         AS total_medicines,
       (SELECT COUNT(*) FROM medicines WHERE dispensing_type = 'OTC')           AS otc_medicines,
       (SELECT COUNT(*) FROM medicines WHERE dispensing_type = 'PRESCRIPTION')  AS prescription_medicines,
       (SELECT COUNT(*) FROM medicines WHERE dispensing_type = 'SPECIAL_AUTH')  AS special_auth_medicines,
       (SELECT COUNT(*) FROM medicines WHERE dispensing_type = 'PROHIBITED')    AS prohibited_medicines,
       (SELECT COUNT(*) FROM inventory WHERE stock_status = 'AVAILABLE')        AS stock_rows_available,
       (SELECT COUNT(*) FROM inventory WHERE stock_status = 'LOW')              AS stock_rows_low,
       (SELECT COUNT(*) FROM inventory WHERE stock_status = 'OUT')              AS stock_rows_out,
       (SELECT COUNT(*) FROM inventory WHERE expiry_date < TRUNC(SYSDATE))      AS batches_expired,
       (SELECT COUNT(*) FROM inventory
         WHERE expiry_date BETWEEN TRUNC(SYSDATE) AND TRUNC(SYSDATE) + 90)      AS batches_expiring_90d,
       (SELECT COUNT(*) FROM reorders WHERE status = 'PENDING')                 AS pending_reorders
FROM dual;

SELECT * FROM v_dashboard;
SELECT alert_type, COUNT(*) AS how_many FROM v_stock_alerts GROUP BY alert_type ORDER BY 2 DESC;
SELECT availability, COUNT(*) AS how_many FROM v_public_availability GROUP BY availability;