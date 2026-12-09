-- 1. 250 random medicines still on the market, in every pharmacy (batch B1)
INSERT INTO inventory (pharmacy_id, medicine_id, batch_no, quantity_on_hand,
                       min_level, expiry_date, stock_status, is_simulated)
SELECT pharmacy_id, medicine_id, batch_no, qty, min_lvl, exp_date,
       CASE WHEN qty = 0 THEN 'OUT'
            WHEN qty <= min_lvl THEN 'LOW'
            ELSE 'AVAILABLE' END,
       'Y'
FROM (
    SELECT p.pharmacy_id, m.medicine_id, 'B1' AS batch_no,
           CASE WHEN DBMS_RANDOM.VALUE < 0.1 THEN 0
                ELSE TRUNC(DBMS_RANDOM.VALUE(1, 200)) END AS qty,
           TRUNC(DBMS_RANDOM.VALUE(10, 31))               AS min_lvl,
           TRUNC(SYSDATE) + TRUNC(DBMS_RANDOM.VALUE(-30, 720)) AS exp_date
    FROM pharmacies p
    CROSS JOIN (
        SELECT medicine_id
        FROM (SELECT medicine_id FROM medicines
              WHERE marketing_end_date IS NULL
              ORDER BY DBMS_RANDOM.VALUE)
        FETCH FIRST 250 ROWS ONLY
    ) m
);

-- 2. 40 controlled (SPECIAL_AUTH) medicines in every pharmacy (batch B2)
INSERT INTO inventory (pharmacy_id, medicine_id, batch_no, quantity_on_hand,
                       min_level, expiry_date, stock_status, is_simulated)
SELECT pharmacy_id, medicine_id, 'B2', qty, 10, exp_date,
       CASE WHEN qty = 0 THEN 'OUT' WHEN qty <= 10 THEN 'LOW' ELSE 'AVAILABLE' END,
       'Y'
FROM (
    SELECT p.pharmacy_id, m.medicine_id,
           TRUNC(DBMS_RANDOM.VALUE(0, 60)) AS qty,
           TRUNC(SYSDATE) + TRUNC(DBMS_RANDOM.VALUE(30, 600)) AS exp_date
    FROM pharmacies p
    CROSS JOIN (
        SELECT medicine_id
        FROM (SELECT medicine_id FROM medicines
              WHERE dispensing_type = 'SPECIAL_AUTH'
              ORDER BY DBMS_RANDOM.VALUE)
        FETCH FIRST 40 ROWS ONLY
    ) m
);

-- 3. The one PROHIBITED medicine, so the dispensing block can be demonstrated (batch B3)
INSERT INTO inventory (pharmacy_id, medicine_id, batch_no, quantity_on_hand,
                       min_level, expiry_date, stock_status, is_simulated)
SELECT p.pharmacy_id, m.medicine_id, 'B3', 50, 10, TRUNC(SYSDATE) + 365, 'AVAILABLE', 'Y'
FROM pharmacies p
CROSS JOIN medicines m
WHERE m.dispensing_type = 'PROHIBITED';

COMMIT;

-- Checks
SELECT stock_status, COUNT(*) AS how_many FROM inventory GROUP BY stock_status ORDER BY 2 DESC;
SELECT COUNT(*) AS already_expired FROM inventory WHERE expiry_date < TRUNC(SYSDATE);
SELECT m.dispensing_type, COUNT(*) AS how_many
FROM inventory i JOIN medicines m ON m.medicine_id = i.medicine_id
GROUP BY m.dispensing_type ORDER BY 2 DESC;