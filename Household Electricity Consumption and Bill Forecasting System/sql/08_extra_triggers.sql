-- =============================================================================
-- INSY 8311: Database Development with PL/SQL (2026-2027/1)
-- Student  : MUHIRE Daddy (ID: 29637)
-- File     : 08_extra_triggers.sql
-- Purpose  : Two more automatic actions (non-audit triggers), bringing the system to
--            four distinct non-audit trigger behaviours:
--              1. TRG_CONSUMPTION_VALIDATE_GUARD  - blocks bad readings, fills derived fields
--              2. TRG_CONSUMPTION_BUDGET_ALERT    - updates budget totals, raises 80% / 100% alerts
--              3. TRG_BILL_TOTAL_AND_LOCK         - recomputes the bill total, locks PAID bills
--              4. TRG_ALERT_FLAG_BUDGET           - flags the budget when an alert is created
--            (plus the three audit-history triggers in 03_security_and_triggers.sql)
-- =============================================================================

-- TRIGGER 3: the bill total is ALWAYS the sum of its three tier charges (calculated value),
-- and a bill that has been PAID can no longer be changed (ORA-20008).
CREATE OR REPLACE TRIGGER TRG_BILL_TOTAL_AND_LOCK
BEFORE INSERT OR UPDATE ON MONTHLY_BILLS
FOR EACH ROW
BEGIN
    IF UPDATING AND :OLD.bill_status = 'PAID' THEN
        RAISE_APPLICATION_ERROR(
            -20008,
            'BILL LOCKED [ORA-20008]: A PAID bill is immutable and cannot be modified.'
        );
    END IF;

    :NEW.total_bill_rwf := ROUND(
        NVL(:NEW.tier1_charge_rwf, 0) + NVL(:NEW.tier2_charge_rwf, 0) + NVL(:NEW.tier3_charge_rwf, 0), 2
    );
END;
/

-- TRIGGER 4: whenever an alert row is created (budget 80 %, exceeded 100 %, forecast overrun),
-- the matching household budget is automatically flagged alert_triggered_yn = 'Y'.
CREATE OR REPLACE TRIGGER TRG_ALERT_FLAG_BUDGET
AFTER INSERT ON BUDGET_ALERTS
FOR EACH ROW
WHEN (NEW.budget_id IS NOT NULL)
BEGIN
    UPDATE HOUSEHOLD_BUDGETS
       SET alert_triggered_yn = 'Y',
           updated_at         = SYSTIMESTAMP
     WHERE budget_id = :NEW.budget_id;
END;
/
