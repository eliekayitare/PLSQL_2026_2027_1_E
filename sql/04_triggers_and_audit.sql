-- ============================================================================
-- 04_triggers_and_audit.sql
-- Automatic SLA Triggers + Audit History Tracking
-- ============================================================================

-- 1. 48-Hour Seller Handover SLA -> Strike + 5% Fine + Ledger Entry
CREATE OR REPLACE TRIGGER trg_seller_handover_sla
AFTER UPDATE OF carrier_handover_at ON shipments
FOR EACH ROW
WHEN (NEW.carrier_handover_at IS NOT NULL AND (OLD.carrier_handover_at IS NULL OR NEW.carrier_handover_at <> OLD.carrier_handover_at))
DECLARE
    v_approved TIMESTAMP;
    v_cust_id  NUMBER;
BEGIN
    SELECT payment_approved_at, customer_id INTO v_approved, v_cust_id
    FROM orders WHERE order_id = :NEW.order_id;

    IF v_approved IS NOT NULL AND (CAST(:NEW.carrier_handover_at AS DATE) - CAST(v_approved AS DATE)) * 24 > 48 THEN
        UPDATE shipments SET seller_late_flag = 'YES' WHERE shipment_id = :NEW.shipment_id;

        FOR r IN (SELECT seller_id, price FROM order_items WHERE order_id = :NEW.order_id) LOOP
            UPDATE sellers
            SET monthly_strikes = monthly_strikes + 1,
                payout_balance  = GREATEST(0, payout_balance - ROUND(r.price * 0.05, 2))
            WHERE seller_id = r.seller_id;

            INSERT INTO sla_penalties_and_vouchers (
                order_id, seller_id, customer_id, record_type, amount, strike_delta, notes
            ) VALUES (
                :NEW.order_id, r.seller_id, v_cust_id, 'SELLER_STRIKE_FINE',
                ROUND(r.price * 0.05, 2), 1, 'Handover exceeded 48-hour SLA'
            );
        END LOOP;
    END IF;
END;
/

-- 2. 5-Strike Automatic Seller Suspension
CREATE OR REPLACE TRIGGER trg_seller_5strike_suspend
BEFORE UPDATE OF monthly_strikes ON sellers
FOR EACH ROW
WHEN (NEW.monthly_strikes >= 5 AND :NEW.seller_status <> 'SUSPENDED')
BEGIN
    :NEW.seller_status := 'SUSPENDED';
END;
/

-- 3. Late Delivery (>3 Days Past Promised Date) -> 10% Shipping Voucher
CREATE OR REPLACE TRIGGER trg_buyer_delay_voucher
AFTER UPDATE OF actual_delivery_at ON shipments
FOR EACH ROW
WHEN (NEW.actual_delivery_at IS NOT NULL AND (OLD.actual_delivery_at IS NULL OR NEW.actual_delivery_at <> OLD.actual_delivery_at))
DECLARE
    v_promised DATE;
    v_cust_id  NUMBER;
    v_freight  NUMBER;
    v_voucher  NUMBER;
BEGIN
    SELECT o.promised_delivery_date, o.customer_id, NVL(SUM(oi.freight_value), 0)
    INTO v_promised, v_cust_id, v_freight
    FROM orders o
    LEFT JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_id = :NEW.order_id
    GROUP BY o.promised_delivery_date, o.customer_id;

    IF TRUNC(:NEW.actual_delivery_at) - v_promised > 3 THEN
        v_voucher := ROUND(v_freight * 0.10, 2);
        UPDATE shipments SET buyer_late_flag = 'YES' WHERE shipment_id = :NEW.shipment_id;

        IF v_voucher > 0 THEN
            UPDATE customers
            SET wallet_balance = wallet_balance + v_voucher
            WHERE customer_id = v_cust_id;

            INSERT INTO sla_penalties_and_vouchers (
                order_id, customer_id, record_type, amount, strike_delta, notes
            ) VALUES (
                :NEW.order_id, v_cust_id, 'BUYER_DELAY_VOUCHER',
                v_voucher, 0, 'Delivered >3 days past promised date'
            );
        END IF;
    END IF;
END;
/

-- 4. Delay Risk Warning Alert Trigger
CREATE OR REPLACE TRIGGER trg_delay_risk_warning
AFTER UPDATE OF delay_risk_flag ON shipments
FOR EACH ROW
WHEN (NEW.delay_risk_flag = 'DELAY_RISK_WARNING' AND NVL(OLD.delay_risk_flag, 'NORMAL') <> 'DELAY_RISK_WARNING')
DECLARE
    v_cust_id NUMBER;
BEGIN
    SELECT customer_id INTO v_cust_id FROM orders WHERE order_id = :NEW.order_id;
    INSERT INTO sla_penalties_and_vouchers (
        order_id, customer_id, record_type, amount, strike_delta, notes
    ) VALUES (
        :NEW.order_id, v_cust_id, 'DELAY_RISK_ALERT',
        0, 0, 'Predicted transit days: ' || NVL(TO_CHAR(:NEW.predicted_transit_days), 'N/A')
    );
END;
/

-- 5. Audit History Trigger on ORDERS
CREATE OR REPLACE TRIGGER trg_audit_orders
AFTER INSERT OR UPDATE OR DELETE ON orders
FOR EACH ROW
DECLARE
    v_action VARCHAR2(15);
    v_pk     VARCHAR2(100);
    v_old    VARCHAR2(1000);
    v_new    VARCHAR2(1000);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_pk     := TO_CHAR(:NEW.order_id);
        v_new    := 'status=' || :NEW.order_status || ',promised=' || TO_CHAR(:NEW.promised_delivery_date, 'YYYY-MM-DD');
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_pk     := TO_CHAR(:NEW.order_id);
        v_old    := 'status=' || :OLD.order_status || ',promised=' || TO_CHAR(:OLD.promised_delivery_date, 'YYYY-MM-DD');
        v_new    := 'status=' || :NEW.order_status || ',promised=' || TO_CHAR(:NEW.promised_delivery_date, 'YYYY-MM-DD');
    ELSE
        v_action := 'DELETE';
        v_pk     := TO_CHAR(:OLD.order_id);
        v_old    := 'status=' || :OLD.order_status;
    END IF;

    INSERT INTO system_audit_history (table_name, record_pk, action_type, old_value, new_value)
    VALUES ('ORDERS', v_pk, v_action, v_old, v_new);
END;
/

-- 6. Audit History Trigger on SELLERS
CREATE OR REPLACE TRIGGER trg_audit_sellers
AFTER UPDATE OF monthly_strikes, payout_balance, seller_status ON sellers
FOR EACH ROW
BEGIN
    INSERT INTO system_audit_history (table_name, record_pk, action_type, old_value, new_value)
    VALUES (
        'SELLERS',
        TO_CHAR(:NEW.seller_id),
        'UPDATE',
        'status=' || :OLD.seller_status || ',strikes=' || :OLD.monthly_strikes || ',payout=' || :OLD.payout_balance,
        'status=' || :NEW.seller_status || ',strikes=' || :NEW.monthly_strikes || ',payout=' || :NEW.payout_balance
    );
END;
/