-- Logs a blocked action in its own transaction, so the log is kept
-- even when the calling action is rolled back.
CREATE OR REPLACE PROCEDURE log_blocked_action (
    p_user    IN VARCHAR2,
    p_table   IN VARCHAR2,
    p_key     IN VARCHAR2,
    p_message IN VARCHAR2
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO audit_history (table_name, record_key, action, new_value, changed_by)
    VALUES (p_table, SUBSTR(p_key, 1, 100), 'BLOCKED', SUBSTR(p_message, 1, 1000),
            SUBSTR(NVL(p_user, USER), 1, 50));
    COMMIT;
END log_blocked_action;
/

-- Trigger 1: keeps stock_status and last_updated correct automatically
CREATE OR REPLACE TRIGGER trg_inv_status
BEFORE INSERT OR UPDATE OF quantity_on_hand, min_level ON inventory
FOR EACH ROW
BEGIN
    :NEW.stock_status := CASE WHEN :NEW.quantity_on_hand = 0 THEN 'OUT'
                              WHEN :NEW.quantity_on_hand <= :NEW.min_level THEN 'LOW'
                              ELSE 'AVAILABLE' END;
    :NEW.last_updated := SYSTIMESTAMP;
END trg_inv_status;
/

-- Trigger 2: creates a reorder request when stock falls to the minimum level
CREATE OR REPLACE TRIGGER trg_inv_reorder
AFTER UPDATE OF quantity_on_hand ON inventory
FOR EACH ROW
WHEN (NEW.quantity_on_hand <= NEW.min_level AND OLD.quantity_on_hand > OLD.min_level)
DECLARE
    v_pending NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_pending
    FROM reorders
    WHERE pharmacy_id = :NEW.pharmacy_id
      AND medicine_id = :NEW.medicine_id
      AND status IN ('PENDING','ORDERED');

    IF v_pending = 0 THEN
        INSERT INTO reorders (pharmacy_id, medicine_id, qty_requested, status, reason)
        VALUES (:NEW.pharmacy_id, :NEW.medicine_id,
                GREATEST(:NEW.min_level * 5, 10), 'PENDING',
                'Auto: stock fell to ' || :NEW.quantity_on_hand
                || ' (minimum ' || :NEW.min_level || ')');
    END IF;
END trg_inv_reorder;
/

-- Trigger 3: blocks a bad stock movement even if someone inserts it directly in SQL
CREATE OR REPLACE TRIGGER trg_mv_guard
BEFORE INSERT ON stock_movements
FOR EACH ROW
DECLARE
    v_username app_users.username%TYPE;
    v_status   app_users.status%TYPE;
    v_qty      inventory.quantity_on_hand%TYPE;
    v_exp      inventory.expiry_date%TYPE;

    PROCEDURE stop (p_code NUMBER, p_inv NUMBER, p_msg VARCHAR2) IS
    BEGIN
        log_blocked_action(v_username, 'STOCK_MOVEMENTS', TO_CHAR(p_inv), p_msg);
        RAISE_APPLICATION_ERROR(p_code, p_msg);
    END stop;
BEGIN
    SELECT username, status INTO v_username, v_status
    FROM app_users WHERE user_id = :NEW.performed_by;

    IF v_status <> 'ACTIVE' THEN
        stop(-20102, :NEW.inventory_id, 'Account ' || v_username || ' is inactive. No action is allowed.');
    END IF;

    SELECT quantity_on_hand, expiry_date INTO v_qty, v_exp
    FROM inventory WHERE inventory_id = :NEW.inventory_id;

    IF :NEW.movement_type = 'DISPENSED' AND v_exp < TRUNC(SYSDATE) THEN
        stop(-20106, :NEW.inventory_id,
             'Blocked: this batch expired on ' || TO_CHAR(v_exp, 'YYYY-MM-DD') || '.');
    END IF;

    IF :NEW.movement_type IN ('DISPENSED','ADJUSTMENT') AND :NEW.quantity > v_qty THEN
        stop(-20107, :NEW.inventory_id,
             'Blocked: only ' || v_qty || ' units in stock, ' || :NEW.quantity || ' requested.');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20108, 'User or inventory row not found for this stock movement.');
END trg_mv_guard;
/

-- Trigger 4: a stock movement updates the quantity on hand automatically
-- RECEIVED adds stock. DISPENSED and ADJUSTMENT (write-off) subtract it.
CREATE OR REPLACE TRIGGER trg_mv_apply
AFTER INSERT ON stock_movements
FOR EACH ROW
BEGIN
    UPDATE inventory
       SET quantity_on_hand = quantity_on_hand
           + CASE WHEN :NEW.movement_type = 'RECEIVED' THEN :NEW.quantity
                  ELSE -:NEW.quantity END
     WHERE inventory_id = :NEW.inventory_id;
END trg_mv_apply;
/

-- Trigger 5: history of any change to a medicine's dispensing class
CREATE OR REPLACE TRIGGER trg_med_audit
AFTER UPDATE OF dispensing_type, rw_category ON medicines
FOR EACH ROW
WHEN (OLD.dispensing_type <> NEW.dispensing_type
      OR NVL(OLD.rw_category, '-') <> NVL(NEW.rw_category, '-'))
BEGIN
    INSERT INTO audit_history (table_name, record_key, action, old_value, new_value)
    VALUES ('MEDICINES', :NEW.fda_product_id, 'UPDATE',
            'type=' || :OLD.dispensing_type || ', rw=' || NVL(:OLD.rw_category, 'none'),
            'type=' || :NEW.dispensing_type || ', rw=' || NVL(:NEW.rw_category, 'none'));
END trg_med_audit;
/

CREATE OR REPLACE PACKAGE pkg_dispensing AS
    e_user_not_found    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_user_not_found,    -20101);
    e_user_inactive     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_user_inactive,     -20102);
    e_role_not_allowed  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_role_not_allowed,  -20103);
    e_prohibited        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_prohibited,        -20104);
    e_prescription_req  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_prescription_req,  -20105);
    e_batch_expired     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_batch_expired,     -20106);
    e_insufficient      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_insufficient,      -20107);
    e_inventory_missing EXCEPTION;  PRAGMA EXCEPTION_INIT(e_inventory_missing, -20108);
    e_wrong_pharmacy    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_wrong_pharmacy,    -20109);
    e_bad_quantity      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_quantity,      -20110);
    e_bad_status        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_status,        -20111);

    FUNCTION get_active_user (p_username IN VARCHAR2,
                              p_role1    IN VARCHAR2,
                              p_role2    IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;

    PROCEDURE dispense (p_username        IN VARCHAR2,
                        p_inventory_id    IN NUMBER,
                        p_quantity        IN NUMBER,
                        p_prescription_no IN VARCHAR2 DEFAULT NULL);

    PROCEDURE receive_stock (p_username     IN VARCHAR2,
                             p_inventory_id IN NUMBER,
                             p_quantity     IN NUMBER);

    PROCEDURE set_user_status (p_admin    IN VARCHAR2,
                               p_username IN VARCHAR2,
                               p_status   IN VARCHAR2);
END pkg_dispensing;
/

CREATE OR REPLACE PACKAGE BODY pkg_dispensing AS

    -- Logs the blocked attempt, then stops with a clear error message
    PROCEDURE block (p_user IN VARCHAR2, p_table IN VARCHAR2, p_key IN VARCHAR2,
                     p_code IN NUMBER,   p_msg   IN VARCHAR2) IS
    BEGIN
        log_blocked_action(p_user, p_table, p_key, p_msg);
        RAISE_APPLICATION_ERROR(p_code, p_msg);
    END block;

    FUNCTION get_active_user (p_username IN VARCHAR2,
                              p_role1    IN VARCHAR2,
                              p_role2    IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
        v_id     app_users.user_id%TYPE;
        v_status app_users.status%TYPE;
        v_role   roles.role_name%TYPE;
    BEGIN
        BEGIN
            SELECT u.user_id, u.status, r.role_name
              INTO v_id, v_status, v_role
              FROM app_users u JOIN roles r ON r.role_id = u.role_id
             WHERE u.username = p_username;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                block(p_username, 'APP_USERS', p_username, -20101,
                      'User ' || p_username || ' does not exist.');
        END;

        IF v_status <> 'ACTIVE' THEN
            block(p_username, 'APP_USERS', p_username, -20102,
                  'Account ' || p_username || ' is inactive. No action is allowed.');
        END IF;

        IF v_role NOT IN (p_role1, NVL(p_role2, p_role1)) THEN
            block(p_username, 'APP_USERS', p_username, -20103,
                  'Role ' || v_role || ' is not allowed to do this action. Allowed: '
                  || p_role1 || NVL2(p_role2, ' or ' || p_role2, '') || '.');
        END IF;
        RETURN v_id;
    END get_active_user;

    PROCEDURE dispense (p_username        IN VARCHAR2,
                        p_inventory_id    IN NUMBER,
                        p_quantity        IN NUMBER,
                        p_prescription_no IN VARCHAR2 DEFAULT NULL) IS
        v_user_id    NUMBER;
        v_user_pharm NUMBER;
        v_pharm      NUMBER;
        v_med        NUMBER;
        v_on_hand    NUMBER;
        v_exp        DATE;
        v_type       VARCHAR2(30);
        v_brand      VARCHAR2(500);
        v_rx_id      NUMBER;
        v_key        VARCHAR2(20) := TO_CHAR(p_inventory_id);
    BEGIN
        v_user_id := get_active_user(p_username, 'PHARMACY_STAFF');

        IF p_quantity IS NULL OR p_quantity <= 0 THEN
            block(p_username, 'STOCK_MOVEMENTS', v_key, -20110, 'Quantity must be greater than zero.');
        END IF;

        BEGIN
            SELECT i.pharmacy_id, i.medicine_id, i.quantity_on_hand, i.expiry_date,
                   m.dispensing_type, m.brand_name
              INTO v_pharm, v_med, v_on_hand, v_exp, v_type, v_brand
              FROM inventory i JOIN medicines m ON m.medicine_id = i.medicine_id
             WHERE i.inventory_id = p_inventory_id
               FOR UPDATE OF i.quantity_on_hand;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                block(p_username, 'STOCK_MOVEMENTS', v_key, -20108,
                      'Inventory row ' || v_key || ' not found.');
        END;

        SELECT pharmacy_id INTO v_user_pharm FROM app_users WHERE user_id = v_user_id;
        IF v_user_pharm IS NULL OR v_user_pharm <> v_pharm THEN
            block(p_username, 'STOCK_MOVEMENTS', v_key, -20109,
                  'Blocked: you can only dispense from your own pharmacy.');
        END IF;

        IF v_type = 'PROHIBITED' THEN
            block(p_username, 'STOCK_MOVEMENTS', v_key, -20104,
                  'Dispensing blocked: ' || v_brand || ' is classified PROHIBITED.');
        END IF;

        IF v_type IN ('PRESCRIPTION', 'SPECIAL_AUTH') THEN
            BEGIN
                SELECT prescription_id INTO v_rx_id
                  FROM prescriptions
                 WHERE prescription_no = p_prescription_no
                   AND medicine_id     = v_med
                   AND status          = 'VALID'
                   AND issued_date    <= TRUNC(SYSDATE)
                   FOR UPDATE;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    block(p_username, 'STOCK_MOVEMENTS', v_key, -20105,
                          'Dispensing blocked: ' || v_brand || ' (' || v_type
                          || ') needs a valid prescription. Prescription '
                          || NVL(p_prescription_no, '(none given)')
                          || ' was not found, is for another medicine, or was already used.');
            END;
        END IF;

        IF v_exp < TRUNC(SYSDATE) THEN
            block(p_username, 'STOCK_MOVEMENTS', v_key, -20106,
                  'Blocked: this batch expired on ' || TO_CHAR(v_exp, 'YYYY-MM-DD') || '.');
        END IF;

        IF p_quantity > v_on_hand THEN
            block(p_username, 'STOCK_MOVEMENTS', v_key, -20107,
                  'Blocked: only ' || v_on_hand || ' units in stock, ' || p_quantity || ' requested.');
        END IF;

        INSERT INTO stock_movements (inventory_id, movement_type, quantity, performed_by, note)
        VALUES (p_inventory_id, 'DISPENSED', p_quantity, v_user_id,
                'Dispensed ' || v_brand
                || CASE WHEN v_rx_id IS NOT NULL THEN ' on prescription ' || p_prescription_no END);

        IF v_rx_id IS NOT NULL THEN
            UPDATE prescriptions SET status = 'USED' WHERE prescription_id = v_rx_id;
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('OK: dispensed ' || p_quantity || ' x ' || v_brand
                             || ' (' || v_type || ')');
    END dispense;

    PROCEDURE receive_stock (p_username     IN VARCHAR2,
                             p_inventory_id IN NUMBER,
                             p_quantity     IN NUMBER) IS
        v_user_id    NUMBER;
        v_user_pharm NUMBER;
        v_pharm      NUMBER;
        v_key        VARCHAR2(20) := TO_CHAR(p_inventory_id);
    BEGIN
        v_user_id := get_active_user(p_username, 'PHARMACY_STAFF');

        IF p_quantity IS NULL OR p_quantity <= 0 THEN
            block(p_username, 'STOCK_MOVEMENTS', v_key, -20110, 'Quantity must be greater than zero.');
        END IF;

        BEGIN
            SELECT pharmacy_id INTO v_pharm FROM inventory
             WHERE inventory_id = p_inventory_id FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                block(p_username, 'STOCK_MOVEMENTS', v_key, -20108,
                      'Inventory row ' || v_key || ' not found.');
        END;

        SELECT pharmacy_id INTO v_user_pharm FROM app_users WHERE user_id = v_user_id;
        IF v_user_pharm IS NULL OR v_user_pharm <> v_pharm THEN
            block(p_username, 'STOCK_MOVEMENTS', v_key, -20109,
                  'Blocked: you can only receive stock for your own pharmacy.');
        END IF;

        INSERT INTO stock_movements (inventory_id, movement_type, quantity, performed_by, note)
        VALUES (p_inventory_id, 'RECEIVED', p_quantity, v_user_id, 'Stock received');
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('OK: received ' || p_quantity || ' units into inventory ' || v_key);
    END receive_stock;

    PROCEDURE set_user_status (p_admin    IN VARCHAR2,
                               p_username IN VARCHAR2,
                               p_status   IN VARCHAR2) IS
        v_admin NUMBER;
        v_old   app_users.status%TYPE;
    BEGIN
        v_admin := get_active_user(p_admin, 'ADMIN');

        IF p_status NOT IN ('ACTIVE', 'INACTIVE') THEN
            block(p_admin, 'APP_USERS', p_username, -20111, 'Status must be ACTIVE or INACTIVE.');
        END IF;

        BEGIN
            SELECT status INTO v_old FROM app_users WHERE username = p_username;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                block(p_admin, 'APP_USERS', p_username, -20101,
                      'User ' || p_username || ' does not exist.');
        END;

        UPDATE app_users SET status = p_status WHERE username = p_username;
        INSERT INTO audit_history (table_name, record_key, action, old_value, new_value, changed_by)
        VALUES ('APP_USERS', p_username, 'UPDATE', 'status=' || v_old, 'status=' || p_status, p_admin);
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('OK: ' || p_username || ' is now ' || p_status);
    END set_user_status;

END pkg_dispensing;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('LOG_BLOCKED_ACTION','TRG_INV_STATUS','TRG_INV_REORDER','TRG_MV_GUARD',
                      'TRG_MV_APPLY','TRG_MED_AUDIT','PKG_DISPENSING')
ORDER BY object_name, object_type;