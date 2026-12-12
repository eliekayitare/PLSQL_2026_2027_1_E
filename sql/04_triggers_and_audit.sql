-- ============================================================================
-- COURSE: INSY 8311 - Database Development with PL/SQL
-- PROJECT: Rwandan Agricultural Market Prices and Food Security Intelligence System
-- SCRIPT: 04_triggers_and_audit.sql (4 Automated Triggers + Full Audit History)
-- ============================================================================

SET SERVEROUTPUT ON;

-- ============================================================================
-- TRIGGER 1 (RULE 5): AUTOMATED 6-MONTH MOVING AVERAGE PRICE SPIKE ALERT
-- Uses a Compound Trigger to avoid ORA-04091 (mutating table) while querying
-- historical prices on DAILY_MARKET_PRICES.
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_price_spike_alert
FOR INSERT OR UPDATE OF unit_price_rwf ON daily_market_prices
COMPOUND TRIGGER

    TYPE t_price_rec IS RECORD (
        price_id       daily_market_prices.price_id%TYPE,
        market_id      daily_market_prices.market_id%TYPE,
        commodity_id   daily_market_prices.commodity_id%TYPE,
        price_date     daily_market_prices.price_date%TYPE,
        unit_price_rwf daily_market_prices.unit_price_rwf%TYPE
    );
    TYPE t_price_list IS TABLE OF t_price_rec INDEX BY PLS_INTEGER;
    g_new_prices t_price_list;

    AFTER EACH ROW IS
        v_idx PLS_INTEGER := g_new_prices.COUNT + 1;
    BEGIN
        g_new_prices(v_idx).price_id       := :NEW.price_id;
        g_new_prices(v_idx).market_id      := :NEW.market_id;
        g_new_prices(v_idx).commodity_id   := :NEW.commodity_id;
        g_new_prices(v_idx).price_date     := :NEW.price_date;
        g_new_prices(v_idx).unit_price_rwf := :NEW.unit_price_rwf;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_avg_6m      NUMBER;
        v_spike_limit NUMBER;
        v_pct_above   NUMBER;
        v_mname       markets.market_name%TYPE;
        v_cname       commodities.commodity_name%TYPE;
    BEGIN
        v_spike_limit := pkg_security.get_threshold('PRICE_SPIKE_PCT');

        FOR i IN 1 .. g_new_prices.COUNT LOOP
            -- Calculate 6-month (180-day) moving average prior to the new price date
            SELECT AVG(unit_price_rwf)
            INTO v_avg_6m
            FROM daily_market_prices
            WHERE market_id = g_new_prices(i).market_id
              AND commodity_id = g_new_prices(i).commodity_id
              AND price_date BETWEEN ADD_MONTHS(g_new_prices(i).price_date, -6)
                                 AND (g_new_prices(i).price_date - 1);

            IF v_avg_6m IS NOT NULL AND v_avg_6m > 0 THEN
                v_pct_above := ROUND(((g_new_prices(i).unit_price_rwf - v_avg_6m) / v_avg_6m) * 100, 2);

                IF v_pct_above >= v_spike_limit THEN
                    SELECT market_name INTO v_mname FROM markets WHERE market_id = g_new_prices(i).market_id;
                    SELECT commodity_name INTO v_cname FROM commodities WHERE commodity_id = g_new_prices(i).commodity_id;

                    INSERT INTO price_alerts (
                        price_id, market_id, commodity_id, observed_price,
                        moving_avg_6m, pct_above_avg, alert_message
                    ) VALUES (
                        g_new_prices(i).price_id,
                        g_new_prices(i).market_id,
                        g_new_prices(i).commodity_id,
                        g_new_prices(i).unit_price_rwf,
                        ROUND(v_avg_6m, 2),
                        v_pct_above,
                        'HIGH PRICE ALERT: ' || v_cname || ' at ' || v_mname || ' reached '
                        || g_new_prices(i).unit_price_rwf || ' RWF (' || v_pct_above
                        || '% above 6-month moving avg of ' || ROUND(v_avg_6m, 2) || ' RWF).'
                    );
                END IF;
            END IF;
        END LOOP;

        g_new_prices.DELETE;
    END AFTER STATEMENT;

END trg_price_spike_alert;
/

-- ============================================================================
-- TRIGGER 2: AUTOMATIC CALCULATION OF BULK TRANSACTION TOTAL VALUE
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_calc_bulk_tx_total
BEFORE INSERT OR UPDATE OF quantity_kg, agreed_price_rwf ON bulk_transactions
FOR EACH ROW
BEGIN
    :NEW.transaction_date := TRUNC(NVL(:NEW.transaction_date, SYSDATE));
    :NEW.total_value_rwf  := ROUND(:NEW.quantity_kg * :NEW.agreed_price_rwf, 2);
END trg_calc_bulk_tx_total;
/

-- ============================================================================
-- FIX FOR TRIGGER 3: COMPOUND TRIGGER TO AVOID ORA-04091 ON BULK_TRANSACTIONS
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_promote_trading_hub
FOR INSERT ON bulk_transactions
COMPOUND TRIGGER

    TYPE t_market_id_tab IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_market_ids t_market_id_tab;

    AFTER EACH ROW IS
    BEGIN
        g_market_ids(g_market_ids.COUNT + 1) := :NEW.market_id;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_total_vol NUMBER;
        v_is_hub    CHAR(1);
    BEGIN
        FOR i IN 1 .. g_market_ids.COUNT LOOP
            SELECT is_hub INTO v_is_hub
            FROM markets
            WHERE market_id = g_market_ids(i);

            IF v_is_hub = 'N' THEN
                SELECT NVL(SUM(quantity_kg), 0) INTO v_total_vol
                FROM bulk_transactions
                WHERE market_id = g_market_ids(i)
                  AND shipment_status <> 'CANCELLED';

                IF v_total_vol >= 10000 THEN
                    UPDATE markets
                    SET is_hub = 'Y'
                    WHERE market_id = g_market_ids(i);
                END IF;
            END IF;
        END LOOP;

        g_market_ids.DELETE;
    END AFTER STATEMENT;

END trg_promote_trading_hub;
/

-- ============================================================================
-- SEED SAMPLE BULK TRANSACTIONS (Demonstrates Trigger 2, Trigger 3 & Question 4)
-- ============================================================================
DECLARE
    v_trader_id NUMBER;
    v_beans_id  NUMBER;
    v_maize_id  NUMBER;
    v_potato_id NUMBER;
BEGIN
    SELECT user_id INTO v_trader_id FROM users WHERE email = 'trader.aline@agri.rw';
    SELECT commodity_id INTO v_beans_id FROM commodities WHERE LOWER(commodity_name) = 'beans' FETCH FIRST 1 ROW ONLY;
    SELECT commodity_id INTO v_maize_id FROM commodities WHERE LOWER(commodity_name) = 'maize' FETCH FIRST 1 ROW ONLY;
    SELECT commodity_id INTO v_potato_id FROM commodities WHERE LOWER(commodity_name) LIKE 'potatoes%' FETCH FIRST 1 ROW ONLY;

    FOR m IN (SELECT market_id, market_name FROM markets FETCH FIRST 6 ROWS ONLY) LOOP
        pkg_market_ops.register_bulk_transaction(v_trader_id, m.market_id, v_beans_id,  4500, 950);
        pkg_market_ops.register_bulk_transaction(v_trader_id, m.market_id, v_maize_id,  6200, 520);
        pkg_market_ops.register_bulk_transaction(v_trader_id, m.market_id, v_potato_id, 3800, 410);
    END LOOP;
    COMMIT;
END;
/
-- ============================================================================
-- TRIGGER 4: BLOCK TAMPERING WITH HISTORICAL VERIFIED PRICES (> 7 DAYS OLD)
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_protect_historical_prices
BEFORE UPDATE OR DELETE ON daily_market_prices
FOR EACH ROW
BEGIN
    IF :OLD.price_date < (TRUNC(SYSDATE) - 7) THEN
        RAISE_APPLICATION_ERROR(
            -20020,
            'Data Integrity Lock: Verified historical market prices older than 7 days ('
            || TO_CHAR(:OLD.price_date, 'YYYY-MM-DD') || ') cannot be modified or deleted.'
        );
    END IF;
END trg_protect_historical_prices;
/

-- ============================================================================
-- AUDIT TRIGGER A: LOG ALL SYSTEM THRESHOLD & SUBSIDY CHANGES
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_audit_thresholds
AFTER UPDATE ON system_thresholds
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (
        table_name, record_id, action_type, column_name,
        old_value, new_value, changed_by, changed_at
    ) VALUES (
        'SYSTEM_THRESHOLDS',
        :NEW.param_code,
        'UPDATE',
        'PARAM_VALUE',
        TO_CHAR(:OLD.param_value),
        TO_CHAR(:NEW.param_value),
        NVL(:NEW.updated_by, pkg_security.g_current_user_id),
        SYSTIMESTAMP
    );
END trg_audit_thresholds;
/

-- ============================================================================
-- AUDIT TRIGGER B: LOG ALL USER ACCOUNT STATUS & ROLE CHANGES
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE OF status, role_id ON users
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO audit_log (
            table_name, record_id, action_type, column_name,
            old_value, new_value, changed_by, changed_at
        ) VALUES (
            'USERS',
            TO_CHAR(:NEW.user_id),
            'INSERT',
            'STATUS',
            NULL,
            :NEW.status,
            pkg_security.g_current_user_id,
            SYSTIMESTAMP
        );
    ELSIF UPDATING THEN
        IF :OLD.status <> :NEW.status THEN
            INSERT INTO audit_log (
                table_name, record_id, action_type, column_name,
                old_value, new_value, changed_by, changed_at
            ) VALUES (
                'USERS',
                TO_CHAR(:NEW.user_id),
                'UPDATE',
                'STATUS',
                :OLD.status,
                :NEW.status,
                pkg_security.g_current_user_id,
                SYSTIMESTAMP
            );
        END IF;

        IF :OLD.role_id <> :NEW.role_id THEN
            INSERT INTO audit_log (
                table_name, record_id, action_type, column_name,
                old_value, new_value, changed_by, changed_at
            ) VALUES (
                'USERS',
                TO_CHAR(:NEW.user_id),
                'UPDATE',
                'ROLE_ID',
                TO_CHAR(:OLD.role_id),
                TO_CHAR(:NEW.role_id),
                pkg_security.g_current_user_id,
                SYSTIMESTAMP
            );
        END IF;
    END IF;
END trg_audit_users;
/

-- ============================================================================
-- SEED SAMPLE BULK TRANSACTIONS (Demonstrates Trigger 2, Trigger 3 & Question 4)
-- ============================================================================
DECLARE
    v_trader_id NUMBER;
    v_beans_id  NUMBER;
    v_maize_id  NUMBER;
    v_potato_id NUMBER;
BEGIN
    SELECT user_id INTO v_trader_id FROM users WHERE email = 'trader.aline@agri.rw';
    SELECT commodity_id INTO v_beans_id FROM commodities WHERE LOWER(commodity_name) = 'beans' FETCH FIRST 1 ROW ONLY;
    SELECT commodity_id INTO v_maize_id FROM commodities WHERE LOWER(commodity_name) = 'maize' FETCH FIRST 1 ROW ONLY;
    SELECT commodity_id INTO v_potato_id FROM commodities WHERE LOWER(commodity_name) LIKE 'potatoes%' FETCH FIRST 1 ROW ONLY;

    FOR m IN (SELECT market_id, market_name FROM markets FETCH FIRST 6 ROWS ONLY) LOOP
        pkg_market_ops.register_bulk_transaction(v_trader_id, m.market_id, v_beans_id,  4500, 950);
        pkg_market_ops.register_bulk_transaction(v_trader_id, m.market_id, v_maize_id,  6200, 520);
        pkg_market_ops.register_bulk_transaction(v_trader_id, m.market_id, v_potato_id, 3800, 410);
    END LOOP;
    COMMIT;
END;
/