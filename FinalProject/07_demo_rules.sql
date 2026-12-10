-- =====================================================================
-- 07_demo_rules.sql : the DEMO, in the order of the demo video (steps 6-9)
-- Do NOT run this whole file at once. Run ONE block at a time
-- (select the lines, then press "Run Script"/F5) and take a screenshot.
-- Users: 1 admin | 2 officer_one | 3 officer_two | 4 manager_one
--        5 passenger_one | 6 passenger_two | 7 officer_gone (INACTIVE)
-- AUTHOR: Benitha SINGIZWA || ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===== STEP 6: BREAK EACH BUSINESS RULE, then do it correctly ===========
-- R3: amount must be above 0                        -> ORA-20011
EXEC pkg_claims.submit_claim(5, 'LAX', DATE '2026-12-01', -500);
-- R3: amount above the maximum (50,000)             -> ORA-20012
EXEC pkg_claims.submit_claim(5, 'LAX', DATE '2026-12-01', 90000);
-- R1: incident date in the future                   -> ORA-20013
EXEC pkg_claims.submit_claim(5, 'LAX', DATE '2027-06-01', 200);
-- R2: filed more than 730 days after the incident   -> ORA-20014
EXEC pkg_claims.submit_claim(5, 'LAX', DATE '2020-01-15', 200);
-- unknown airport                                   -> ORA-20021
EXEC pkg_claims.submit_claim(5, 'ZZZZ', DATE '2026-12-01', 200);
-- a CORRECT claim of 1,500 (above the 1,000 manager limit)
EXEC pkg_claims.submit_claim(5, 'LAX', DATE '2026-12-01', 1500);

-- R5: an officer cannot pay out more than 1,000      -> ORA-20016
EXEC pkg_claims.decide_claim(2, pkg_claims.last_app_claim, 'APPROVE');
-- R4: payout above the claimed amount                -> ORA-20015
EXEC pkg_claims.decide_claim(2, pkg_claims.last_app_claim, 'SETTLE', 2000);
-- the MANAGER may approve the large payout (settle for 1,200)
EXEC pkg_claims.approve_large(4, pkg_claims.last_app_claim, 1200, 'Receipt checked');
-- R6: the claim is now closed; changing it again     -> ORA-20017
EXEC pkg_claims.decide_claim(2, pkg_claims.last_app_claim, 'DENY');

-- A small claim an officer CAN decide alone
EXEC pkg_claims.submit_claim(5, 'JFK', DATE '2026-11-20', 250);
EXEC pkg_claims.decide_claim(2, pkg_claims.last_app_claim, 'SETTLE', 200, 'Partial: item was old');

-- R8: officer must be active                          -> ORA-20018
EXEC pkg_claims.submit_claim(5, 'MIA', DATE '2026-12-03', 90);
EXEC pkg_claims.assign_claim(1, pkg_claims.last_app_claim, 7);
-- a valid assignment
EXEC pkg_claims.assign_claim(1, pkg_claims.last_app_claim, 3);

-- ===== STEP 7: ROLES AND INACTIVE ACCOUNTS ARE STOPPED =================
-- wrong role: a passenger tries to decide a claim     -> ORA-20002
EXEC pkg_claims.decide_claim(5, pkg_claims.last_app_claim, 'APPROVE');
-- wrong role: an officer tries to load data           -> ORA-20002
EXEC pkg_load.run_load(p_user_id => 2);
-- inactive officer (user 7)                           -> ORA-20001
EXEC pkg_claims.decide_claim(7, pkg_claims.last_app_claim, 'DENY');
-- the admin deactivates officer_two, who is then blocked
EXEC pkg_admin.set_user_active(1, 3, 'N');
EXEC pkg_claims.decide_claim(3, pkg_claims.last_app_claim, 'DENY');
-- reactivate (so later demos work)
EXEC pkg_admin.set_user_active(1, 3, 'Y');
-- a passenger sees only their own claims
EXEC pkg_claims.my_claims(5);
EXEC pkg_claims.my_claims(6);

-- ===== STEP 8: THE TRIGGERS FIRE ======================================
-- Triggers: SELECT trigger_name, triggering_event, table_name, status FROM user_triggers ORDER BY 1;
-- (a) HIGH-VALUE alert: created by the 1,500 claim above
SELECT alert_type, severity, airport_code, message FROM alerts ORDER BY alert_id DESC FETCH FIRST 3 ROWS ONLY;
-- (b) MANAGER FLAG filled automatically (Y for the 1,500 claim, N for the 250 claim)
SELECT claim_number, claim_amount, needs_manager_ok FROM claims WHERE source = 'APP' ORDER BY claim_id;
-- (c) STATUS DATES filled automatically when a claim closed
SELECT claim_number, status_id, closed_date, days_to_close FROM claims WHERE source = 'APP' ORDER BY claim_id;
-- (d) LOCK: direct SQL on a closed claim is blocked too  -> ORA-20017
DECLARE
  v_id NUMBER := pkg_claims.first_app_claim;
BEGIN
  UPDATE claims SET claim_amount = 5 WHERE claim_id = v_id;
END;
/
ROLLBACK;
-- (e) HOT-SPOT alert. Find a SMALL airport and its normal monthly level:
SELECT airport_code, COUNT(*) AS claims_in_file,
       ROUND(COUNT(*) / COUNT(DISTINCT TRUNC(received_date,'MM')), 1) AS normal_per_month
  FROM claims WHERE source = 'TSA_FILE'
 GROUP BY airport_code
HAVING COUNT(*) BETWEEN 8 AND 30
 ORDER BY normal_per_month FETCH FIRST 5 ROWS ONLY;
--  4 claims > 150% of a normal 1 per month:
BEGIN
  FOR i IN 1 .. 4 LOOP
    pkg_claims.submit_claim(6, 'LNY', DATE '2026-12-02', 80);
  END LOOP;
END;
/
EXEC pkg_claims.show_alerts(4);
-- REOPEN: only an admin, with a reason
EXEC pkg_claims.reopen_claim(2, pkg_claims.first_app_claim, 'Customer sent a receipt');   -- officer: ORA-20002
EXEC pkg_claims.reopen_claim(1, pkg_claims.first_app_claim, 'x');                          -- reason too short: ORA-20023
EXEC pkg_claims.reopen_claim(1, pkg_claims.first_app_claim, 'Customer sent a receipt');   -- OK

-- ===== STEP 9: THE HISTORY (who, what, when) ===========================
SELECT TO_CHAR(changed_at,'DD-MON HH24:MI:SS') changed_at, changed_by, action_type, table_name, record_id,
       column_name, old_value, new_value
  FROM audit_log ORDER BY audit_id DESC FETCH FIRST 15 ROWS ONLY;
