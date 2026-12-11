-- ======================================================================
-- File:   triggers.sql
-- Course: INSY 8311 - Database Development with PL/SQL
-- Final Project
-- Author: BYIRINGIRO FRED | ID: 20251IMA024
-- ============================================================================



//this check the role of user in user table if is around to approve listing table

CREATE OR REPLACE TRIGGER trg_check_approver_role
BEFORE UPDATE OF listing_status ON listings
FOR EACH ROW
WHEN (UPPER(NEW.listing_status) = 'APPROVED')
DECLARE
    v_role NUMBER;
BEGIN
    SELECT role_id INTO v_role
    FROM users
    WHERE user_id = :NEW.approved_by;

    IF v_role NOT IN (1, 4) THEN
        RAISE_APPLICATION_ERROR(-20001, 'Access Denied: Only Admin or Verifier can approve listings.');
    END IF;
END;
/

//this trigger prevent anyone to delete or update sales with status of pending 

CREATE OR REPLACE TRIGGER trg_sec_protect_completed_sale
BEFORE DELETE ON sales
FOR EACH ROW
BEGIN
    IF UPPER(:OLD.sale_status) = 'COMPLETED' THEN
        RAISE_APPLICATION_ERROR(-20020, 'Security Error: Completed sales cannot be deleted.');
    END IF;
END;
/

// this trigger also blocks modifications of amount and payment status in payments table

CREATE OR REPLACE TRIGGER trg_sec_lock_paid_payment
BEFORE UPDATE OF amount, payment_status ON payments
FOR EACH ROW
BEGIN
    IF UPPER(:OLD.payment_status) IN ('PAID', 'COMPLETED') THEN
        RAISE_APPLICATION_ERROR(-20030, 'Security Error: Paid transactions are locked and cannot be modified.');
    END IF;
END;
/

// this record price change on sales into auditings table and get client's ip address by sys_context

CREATE OR REPLACE TRIGGER trg_sec_audit_sale_price
AFTER UPDATE OF sale_price ON sales
FOR EACH ROW
WHEN (OLD.sale_price <> NEW.sale_price)
BEGIN
    INSERT INTO audit_log (
        user_id,
        action_type,
        table_name,
        record_id,
        action_timestamp,
        old_value,
        new_value,
        ip_address
    ) VALUES (
        :NEW.seller_id,
        'PRICE_CHANGE',
        'SALES',
        :NEW.sale_id,
        SYSTIMESTAMP,
        TO_CHAR(:OLD.sale_price),
        TO_CHAR(:NEW.sale_price),
        NVL(SYS_CONTEXT('USERENV', 'IP_ADDRESS'), '127.0.0.1')
    );
END;
/
