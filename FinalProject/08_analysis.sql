-- =====================================================================
-- 08_analysis.sql : the ANSWERS. One view per question, plus a package that
-- builds the monthly table used by the prediction later.
-- Run after the data is loaded. Then run 09_analysis.py for charts + findings.
--
-- Q1  Which airports and airlines have the most claims and the highest value?
-- Q2  Which item categories are claimed most, and how are they decided?
-- Q3  Which months and weekdays are the peak periods?   (forecast: next step)
-- Q4  What share of the claimed amount is actually paid, by item, airline, airport?
--     (replaces "time to close": the TSA file has no closing date)
--
-- Notes on the data (say these in the demo):
--  * 22% of claims have an UNKNOWN amount (the TSA stopped recording amounts after 2009).
--    They count in claim COUNTS but are left out of every amount and payout calculation.
--  * "Decided" = Approved, Settled or Denied.
-- AUTHOR: Benitha SINGIZWA || ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Base view: every claim with its names instead of ids
CREATE OR REPLACE VIEW v_claims_detail AS
SELECT c.claim_id, c.claim_number, c.received_date, c.incident_date,
       c.airport_code, a.airport_name,
       al.airline_name, t.type_name, s.site_name, i.item_name,
       c.claim_amount, c.close_amount, c.status_id, st.status_name, c.disposition, c.source
  FROM claims c
  JOIN airports a            ON a.airport_code = c.airport_code
  JOIN claim_statuses st     ON st.status_id   = c.status_id
  LEFT JOIN airlines al      ON al.airline_id  = c.airline_id
  LEFT JOIN claim_types t    ON t.type_id      = c.type_id
  LEFT JOIN claim_sites s    ON s.site_id      = c.site_id
  LEFT JOIN item_categories i ON i.item_cat_id = c.item_cat_id;

-- ---------- Q1 ----------
CREATE OR REPLACE VIEW v_q1_airports AS
SELECT airport_code, airport_name,
       COUNT(*)                     AS claims,
       COUNT(claim_amount)          AS claims_with_amount,
       ROUND(SUM(claim_amount), 2)  AS total_claimed,
       ROUND(AVG(claim_amount), 2)  AS avg_claim
  FROM v_claims_detail
 GROUP BY airport_code, airport_name;

CREATE OR REPLACE VIEW v_q1_airlines AS
SELECT airline_name,
       COUNT(*)                     AS claims,
       COUNT(claim_amount)          AS claims_with_amount,
       ROUND(SUM(claim_amount), 2)  AS total_claimed,
       ROUND(AVG(claim_amount), 2)  AS avg_claim
  FROM v_claims_detail
 WHERE airline_name IS NOT NULL
 GROUP BY airline_name;

-- ---------- Q2 ----------
CREATE OR REPLACE VIEW v_q2_items AS
SELECT item_name,
       COUNT(*)                                            AS claims,
       SUM(CASE WHEN status_id IN (3,4,5) THEN 1 ELSE 0 END) AS decided,
       SUM(CASE WHEN status_id = 3 THEN 1 ELSE 0 END)      AS approved,
       SUM(CASE WHEN status_id = 4 THEN 1 ELSE 0 END)      AS settled,
       SUM(CASE WHEN status_id = 5 THEN 1 ELSE 0 END)      AS denied
  FROM v_claims_detail
 WHERE item_name IS NOT NULL
 GROUP BY item_name;

CREATE OR REPLACE VIEW v_q2_status AS
SELECT status_name, COUNT(*) AS claims
  FROM v_claims_detail
 GROUP BY status_name;

-- ---------- Q3 ----------
CREATE OR REPLACE VIEW v_q3_monthly AS
SELECT TRUNC(received_date, 'MM') AS month_start, COUNT(*) AS claims
  FROM v_claims_detail
 GROUP BY TRUNC(received_date, 'MM');

-- average claims in each calendar month, over the full years 2004-2014
CREATE OR REPLACE VIEW v_q3_month_of_year AS
SELECT month_no, ROUND(AVG(n)) AS avg_claims
  FROM (SELECT EXTRACT(YEAR FROM received_date) AS yr,
               EXTRACT(MONTH FROM received_date) AS month_no,
               COUNT(*) AS n
          FROM v_claims_detail
         WHERE EXTRACT(YEAR FROM received_date) BETWEEN 2004 AND 2014
         GROUP BY EXTRACT(YEAR FROM received_date), EXTRACT(MONTH FROM received_date))
 GROUP BY month_no;

-- weekday on which the incident happened (1 = Monday ... 7 = Sunday)
CREATE OR REPLACE VIEW v_q3_weekday AS
SELECT TRUNC(incident_date) - TRUNC(incident_date, 'IW') + 1 AS iso_dow,
       TO_CHAR(MIN(incident_date), 'FMDay', 'NLS_DATE_LANGUAGE=ENGLISH') AS day_name,
       COUNT(*) AS claims
  FROM v_claims_detail
 GROUP BY TRUNC(incident_date) - TRUNC(incident_date, 'IW') + 1;

-- ---------- Q4 : payout share = paid / claimed, decided claims with both amounts ----------
CREATE OR REPLACE VIEW v_q4_items AS
SELECT item_name AS name, COUNT(*) AS n,
       ROUND(SUM(claim_amount), 2) AS claimed, ROUND(SUM(close_amount), 2) AS paid,
       ROUND(100 * SUM(close_amount) / SUM(claim_amount), 1) AS paid_pct
  FROM v_claims_detail
 WHERE status_id IN (3,4,5) AND claim_amount > 0 AND close_amount IS NOT NULL AND item_name IS NOT NULL
 GROUP BY item_name;

CREATE OR REPLACE VIEW v_q4_airlines AS
SELECT airline_name AS name, COUNT(*) AS n,
       ROUND(SUM(claim_amount), 2) AS claimed, ROUND(SUM(close_amount), 2) AS paid,
       ROUND(100 * SUM(close_amount) / SUM(claim_amount), 1) AS paid_pct
  FROM v_claims_detail
 WHERE status_id IN (3,4,5) AND claim_amount > 0 AND close_amount IS NOT NULL AND airline_name IS NOT NULL
 GROUP BY airline_name;

CREATE OR REPLACE VIEW v_q4_airports AS
SELECT airport_code AS name, COUNT(*) AS n,
       ROUND(SUM(claim_amount), 2) AS claimed, ROUND(SUM(close_amount), 2) AS paid,
       ROUND(100 * SUM(close_amount) / SUM(claim_amount), 1) AS paid_pct
  FROM v_claims_detail
 WHERE status_id IN (3,4,5) AND claim_amount > 0 AND close_amount IS NOT NULL
 GROUP BY airport_code;

-- =====================================================================
-- Monthly table = the input of the prediction (one row per airport and month)
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_analytics AS
  PROCEDURE refresh_monthly_stats (p_user_id IN NUMBER);
END pkg_analytics;
/

CREATE OR REPLACE PACKAGE BODY pkg_analytics AS
  PROCEDURE refresh_monthly_stats (p_user_id IN NUMBER) IS
    v_rows NUMBER;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_ANALYTICS');
    DELETE FROM monthly_claim_stats;
    INSERT INTO monthly_claim_stats (airport_code, month_start, claim_count, total_claimed)
    SELECT airport_code, TRUNC(received_date, 'MM'), COUNT(*), SUM(claim_amount)
      FROM claims
     GROUP BY airport_code, TRUNC(received_date, 'MM');
    v_rows := SQL%ROWCOUNT;
    pkg_security.log_action('ADMIN', 'MONTHLY_CLAIM_STATS', NULL, NULL, NULL,
                            v_rows || ' rows rebuilt', 'Monthly statistics refresh');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Monthly statistics rebuilt: ' || TO_CHAR(v_rows, 'FM999,999,990') ||
                         ' airport-months.');
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END refresh_monthly_stats;
END pkg_analytics;
/
SHOW ERRORS

-- Run this, then check:
EXEC pkg_analytics.refresh_monthly_stats(1);
-- This block to check the monthly table is correct:
SET SERVEROUTPUT ON SIZE UNLIMITED
-- To get the number of rows in the monthly table:
SELECT COUNT(*) FROM monthly_claim_stats;
SELECT * FROM v_q1_airports ORDER BY claims DESC FETCH FIRST 10 ROWS ONLY;
