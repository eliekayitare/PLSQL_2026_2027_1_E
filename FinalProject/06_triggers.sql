-- =====================================================================
-- 06_triggers.sql : AUTOMATIC ACTIONS + HISTORY
-- Run after 05_claims_pkg.sql.
--
-- 5 automatic actions (each reacts to a real event):
--   1. trg_claims_hotspot       AFTER INSERT  -> alert when an airport gets an unusual
--                                                number of new claims in 30 days
--   2. trg_claims_high_value    AFTER INSERT  -> alert when a claim is above the manager limit
--   3. trg_claims_manager_flag  BEFORE INSERT/UPDATE -> fills needs_manager_ok from the amount
--   4. trg_claims_status_dates  BEFORE UPDATE -> fills closed_date and days_to_close when a
--                                                claim becomes final (clears them on reopen)
--   5. trg_claims_lock          BEFORE UPDATE/DELETE -> BLOCKS changes to a closed claim (R6)
-- History (who, what, when):
--   6. trg_claims_audit         AFTER INSERT/UPDATE/DELETE on claims
--   7. trg_users_audit          AFTER UPDATE of is_active / role_id on app_users
--
-- Triggers 1-4 and the audit only act on claims made in the app (source = 'APP'),
-- so the 148,727 historical rows from the TSA file are never touched or flooded with alerts.
-- AUTHOR: Benitha SINGIZWA || ID: 27908
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Hot-spot alert.  A COMPOUND trigger is used because a normal row trigger
--    may not read the table it is firing on (ORA-04091, "mutating table").
--    Rows are collected one by one; the checks run once, after the statement.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_claims_hotspot
FOR INSERT ON claims
COMPOUND TRIGGER

  TYPE t_codes IS TABLE OF NUMBER INDEX BY VARCHAR2(4);
  g_codes t_codes;

  AFTER EACH ROW IS
  BEGIN
    IF :NEW.source = 'APP' THEN
      g_codes(:NEW.airport_code) := 1;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_code   VARCHAR2(4);
    v_recent NUMBER;
    v_avg    NUMBER;
    v_open   NUMBER;
  BEGIN
    v_code := g_codes.FIRST;
    WHILE v_code IS NOT NULL LOOP
      -- claims received at this airport in the last 30 days
      SELECT COUNT(*) INTO v_recent
        FROM claims
       WHERE airport_code = v_code AND received_date >= TRUNC(SYSDATE) - 30;

      -- normal level: average claims per month in the TSA history (months that had claims)
      SELECT COUNT(*) / NULLIF(COUNT(DISTINCT TRUNC(received_date,'MM')), 0) INTO v_avg
        FROM claims
       WHERE airport_code = v_code AND source = 'TSA_FILE';

      IF v_avg IS NOT NULL AND v_recent > v_avg * pkg_rules.c_hotspot_percent / 100 THEN
        -- do not repeat the same unread alert within one day
        SELECT COUNT(*) INTO v_open
          FROM alerts
         WHERE alert_type = 'HOTSPOT' AND airport_code = v_code AND is_read = 'N'
           AND created_at > SYSTIMESTAMP - INTERVAL '1' DAY;
        IF v_open = 0 THEN
          INSERT INTO alerts (alert_type, airport_code, message, severity)
          VALUES ('HOTSPOT', v_code,
                  v_recent || ' claims in 30 days at ' || v_code || ', above ' ||
                  pkg_rules.c_hotspot_percent || '% of its normal ' || ROUND(v_avg, 1) || ' per month',
                  'HIGH');
        END IF;
      END IF;
      v_code := g_codes.NEXT(v_code);
    END LOOP;
    g_codes.DELETE;
  END AFTER STATEMENT;

END trg_claims_hotspot;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 2. High-value alert: a value crosses a limit
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_claims_high_value
AFTER INSERT ON claims
FOR EACH ROW
WHEN (NEW.source = 'APP')
BEGIN
  IF :NEW.claim_amount > pkg_rules.c_manager_approval_limit THEN
    INSERT INTO alerts (alert_type, airport_code, claim_id, message, severity)
    VALUES ('HIGH_VALUE', :NEW.airport_code, :NEW.claim_id,
            'High-value claim ' || :NEW.claim_number || ': ' ||
            TO_CHAR(:NEW.claim_amount, 'FM999,999,990.00') || ' is above the ' ||
            TO_CHAR(pkg_rules.c_manager_approval_limit, 'FM999,999,990.00') || ' limit',
            'HIGH');
  END IF;
END trg_claims_high_value;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 3. Calculated value: does this claim need a manager?
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_claims_manager_flag
BEFORE INSERT OR UPDATE OF claim_amount ON claims
FOR EACH ROW
WHEN (NEW.source = 'APP')
BEGIN
  :NEW.needs_manager_ok := CASE WHEN :NEW.claim_amount > pkg_rules.c_manager_approval_limit
                                THEN 'Y' ELSE 'N' END;
END trg_claims_manager_flag;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 4. Status change fills the dates (this also gives "days to close" for app claims)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_claims_status_dates
BEFORE UPDATE OF status_id ON claims
FOR EACH ROW
WHEN (NEW.source = 'APP')
DECLARE
  v_new_final claim_statuses.is_final%TYPE;
  v_old_final claim_statuses.is_final%TYPE;
BEGIN
  SELECT is_final INTO v_new_final FROM claim_statuses WHERE status_id = :NEW.status_id;
  SELECT is_final INTO v_old_final FROM claim_statuses WHERE status_id = :OLD.status_id;

  IF v_new_final = 'Y' AND v_old_final = 'N' THEN          -- just closed
    :NEW.closed_date   := TRUNC(SYSDATE);
    :NEW.days_to_close := GREATEST(TRUNC(SYSDATE) - :NEW.received_date, 0);
  ELSIF v_new_final = 'N' AND v_old_final = 'Y' THEN        -- reopened
    :NEW.closed_date   := NULL;
    :NEW.days_to_close := NULL;
  END IF;
END trg_claims_status_dates;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 5. Blocking trigger: a closed claim cannot be changed or deleted (rule R6)
--    It protects ALL claims, including the historical file rows.
--    Only PKG_CLAIMS.REOPEN_CLAIM (admin) can step around it.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_claims_lock
BEFORE UPDATE OR DELETE ON claims
FOR EACH ROW
DECLARE
  v_final claim_statuses.is_final%TYPE;
BEGIN
  SELECT is_final INTO v_final FROM claim_statuses WHERE status_id = :OLD.status_id;
  IF v_final = 'Y' AND NOT pkg_claims.g_reopening THEN
    RAISE_APPLICATION_ERROR(-20017, 'Claim ' || :OLD.claim_number ||
      ' is closed and cannot be changed (rule R6). Only an admin can reopen it.');
  END IF;
END trg_claims_lock;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 6. History of claims: who, what changed, when (application user from PKG_SECURITY)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_claims_audit
AFTER INSERT OR UPDATE OR DELETE ON claims
FOR EACH ROW
DECLARE
  PROCEDURE chg (p_id IN NUMBER, p_col IN VARCHAR2, p_old IN VARCHAR2, p_new IN VARCHAR2) IS
  BEGIN
    IF NVL(p_old, '~') <> NVL(p_new, '~') THEN
      pkg_security.log_action('UPDATE', 'CLAIMS', TO_CHAR(p_id), p_col, p_old, p_new);
    END IF;
  END chg;
BEGIN
  IF INSERTING THEN
    IF :NEW.source = 'APP' THEN
      pkg_security.log_action('INSERT', 'CLAIMS', TO_CHAR(:NEW.claim_id), NULL, NULL,
        :NEW.claim_number || ' amount=' || :NEW.claim_amount || ' airport=' || :NEW.airport_code);
    END IF;
  ELSIF UPDATING THEN
    IF :OLD.source = 'APP' THEN
      chg(:OLD.claim_id, 'STATUS_ID',        TO_CHAR(:OLD.status_id),        TO_CHAR(:NEW.status_id));
      chg(:OLD.claim_id, 'CLAIM_AMOUNT',     TO_CHAR(:OLD.claim_amount),     TO_CHAR(:NEW.claim_amount));
      chg(:OLD.claim_id, 'CLOSE_AMOUNT',     TO_CHAR(:OLD.close_amount),     TO_CHAR(:NEW.close_amount));
      chg(:OLD.claim_id, 'ASSIGNED_OFFICER', TO_CHAR(:OLD.assigned_officer), TO_CHAR(:NEW.assigned_officer));
    END IF;
  ELSIF DELETING THEN
    IF :OLD.source = 'APP' THEN
      pkg_security.log_action('DELETE', 'CLAIMS', TO_CHAR(:OLD.claim_id), NULL, :OLD.claim_number, NULL);
    END IF;
  END IF;
END trg_claims_audit;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 7. History of users: activating, deactivating, changing a role
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_users_audit
AFTER UPDATE OF is_active, role_id ON app_users
FOR EACH ROW
BEGIN
  IF :OLD.is_active <> :NEW.is_active THEN
    pkg_security.log_action('ADMIN', 'APP_USERS', TO_CHAR(:OLD.user_id), 'IS_ACTIVE',
                            :OLD.is_active, :NEW.is_active, 'User ' || :OLD.username);
  END IF;
  IF :OLD.role_id <> :NEW.role_id THEN
    pkg_security.log_action('ADMIN', 'APP_USERS', TO_CHAR(:OLD.user_id), 'ROLE_ID',
                            TO_CHAR(:OLD.role_id), TO_CHAR(:NEW.role_id), 'User ' || :OLD.username);
  END IF;
END trg_users_audit;
/
SHOW ERRORS

-- Check: SELECT trigger_name, triggering_event, table_name, status FROM user_triggers ORDER BY 1;
SELECT trigger_name, triggering_event, status
  FROM user_triggers
 ORDER BY trigger_name;