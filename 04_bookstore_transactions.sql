SET DEFINE OFF;
SET SERVEROUTPUT ON;

-- 1. SEED USERS
MERGE INTO app_users u USING (
    SELECT d.uname, d.fname, r.role_id FROM (
        SELECT 'student_alex' uname, 'Alex Uwimana' fname, 'CLIENT' rname FROM DUAL UNION ALL
        SELECT 'mgr_claire', 'Claire Mukama', 'MANAGER' FROM DUAL UNION ALL
        SELECT 'admin_eric', 'Eric Nshimye', 'ADMIN' FROM DUAL
    ) d JOIN roles r ON r.role_name = d.rname
) s ON (UPPER(u.username) = UPPER(s.uname))
WHEN NOT MATCHED THEN INSERT (username, full_name, role_id, is_active, created_at) VALUES (s.uname, s.fname, s.role_id, 'Y', SYSDATE);
COMMIT;

-- 2. This is PACKAGE HEADER
CREATE OR REPLACE PACKAGE pkg_bookstore_txn AS
    PROCEDURE log_audit(p_user VARCHAR2, p_act VARCHAR2, p_tbl VARCHAR2, p_id NUMBER, p_old VARCHAR2 DEFAULT NULL, p_new VARCHAR2 DEFAULT NULL);
    PROCEDURE place_order(p_cust NUMBER, p_staff NUMBER, p_book NUMBER, p_qty NUMBER, p_disc NUMBER DEFAULT 0, p_pay VARCHAR2 DEFAULT 'MOMO');
    PROCEDURE restock_book(p_mgr NUMBER, p_book NUMBER, p_add NUMBER, p_sup VARCHAR2 DEFAULT 'Campus Supply Co.');
END pkg_bookstore_txn;
/

-- 3. PACKAGE BODY
CREATE OR REPLACE PACKAGE BODY pkg_bookstore_txn AS

--This is Write to audit log
    PROCEDURE log_audit(p_user VARCHAR2, p_act VARCHAR2, p_tbl VARCHAR2, p_id NUMBER, p_old VARCHAR2 DEFAULT NULL, p_new VARCHAR2 DEFAULT NULL) IS
    BEGIN
        INSERT INTO audit_log (changed_at, changed_by, action, table_name, record_id, old_value, new_value)
        VALUES (SYSTIMESTAMP, p_user, p_act, p_tbl, p_id, p_old, p_new);
    END log_audit;

--This is Process order
    PROCEDURE place_order(p_cust NUMBER, p_staff NUMBER, p_book NUMBER, p_qty NUMBER, p_disc NUMBER DEFAULT 0, p_pay VARCHAR2 DEFAULT 'MOMO') IS
        v_role VARCHAR2(20); v_user VARCHAR2(50); v_title VARCHAR2(250);
        v_price NUMBER; v_old NUMBER; v_new NUMBER; v_total NUMBER; v_oid NUMBER;
    BEGIN
        SELECT r.role_name, u.username INTO v_role, v_user FROM app_users u JOIN roles r ON u.role_id = r.role_id WHERE u.user_id = p_staff AND u.is_active = 'Y'; -- Get staff
        pkg_rules_sec.check_permission(v_role, 'PLACE_ORDER'); 

        IF p_qty <= 0 OR p_qty > pkg_rules_sec.get_rule('MAX_ORDER_QTY') THEN RAISE_APPLICATION_ERROR(-20020, 'Invalid quantity'); END IF;
        IF p_disc < 0 OR p_disc > pkg_rules_sec.get_rule('MAX_DISCOUNT_PCT') THEN RAISE_APPLICATION_ERROR(-20021, 'Invalid discount'); END IF;

        SELECT title, price, stock_qty INTO v_title, v_price, v_old FROM books WHERE book_id = p_book FOR UPDATE; 
        IF v_old < p_qty THEN RAISE_APPLICATION_ERROR(-20022, 'Insufficient stock'); END IF;

        v_new   := v_old - p_qty;                                                                                  
        v_total := ROUND((v_price * p_qty * (1 - p_disc/100)) * (1 + pkg_rules_sec.get_rule('CAMPUS_TAX_RATE')), 2); 

        INSERT INTO orders (customer_id, processed_by, order_date, discount_pct, payment_method, status, total_amount)
        VALUES (p_cust, p_staff, SYSDATE, p_disc, UPPER(p_pay), 'COMPLETED', v_total) RETURNING order_id INTO v_oid; 

        INSERT INTO order_items (order_id, book_id, quantity, unit_price) VALUES (v_oid, p_book, p_qty, v_price);    
        UPDATE books SET stock_qty = v_new WHERE book_id = p_book;                                                  
        log_audit(v_user, 'PLACE_ORDER', 'ORDERS', v_oid, 'stock_qty=' || v_old, 'stock_qty=' || v_new || ', total=' || v_total); 
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Order #' || v_oid || ' completed for "' || SUBSTR(v_title, 1, 50) || '" | Qty: ' || p_qty || ' | Total: ' || v_total);
    EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE; 
    END place_order;

    PROCEDURE restock_book(p_mgr NUMBER, p_book NUMBER, p_add NUMBER, p_sup VARCHAR2 DEFAULT 'Campus Supply Co.') IS
        v_role VARCHAR2(20); v_user VARCHAR2(50); v_old NUMBER; v_new NUMBER;
    BEGIN
        SELECT r.role_name, u.username INTO v_role, v_user FROM app_users u JOIN roles r ON u.role_id = r.role_id WHERE u.user_id = p_mgr AND u.is_active = 'Y'; -- Get manager
        pkg_rules_sec.check_permission(v_role, 'RESTOCK_BOOKS'); 
        IF p_add <= 0 THEN RAISE_APPLICATION_ERROR(-20023, 'Restock must be > 0'); END IF;

        SELECT stock_qty INTO v_old FROM books WHERE book_id = p_book FOR UPDATE; 
        v_new := v_old + p_add;                                                  

        UPDATE books SET stock_qty = v_new WHERE book_id = p_book;                
        INSERT INTO restock_logs (book_id, manager_id, qty_added, supplier_name, restock_date) VALUES (p_book, p_mgr, p_add, p_sup, SYSDATE);
        UPDATE stock_alerts SET is_resolved = 'Y' WHERE book_id = p_book AND is_resolved = 'N' AND v_new > pkg_rules_sec.get_rule('LOW_STOCK_THRESHOLD');
        log_audit(v_user, 'RESTOCK_BOOK', 'BOOKS', p_book, 'stock_qty=' || v_old, 'stock_qty=' || v_new || ' (+' || p_add || ')');
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Restocked book_id=' || p_book || ' | Stock: ' || v_old || ' -> ' || v_new);
    EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE; 
    END restock_book;

END pkg_bookstore_txn;
/
-- 4. TEST & VERIFY
DECLARE
    v_c NUMBER; v_m NUMBER; v_b NUMBER;
BEGIN
    SELECT user_id INTO v_c FROM app_users WHERE username = 'student_alex';
    SELECT user_id INTO v_m FROM app_users WHERE username = 'mgr_claire';
    SELECT MIN(book_id) INTO v_b FROM books WHERE stock_qty >= 5;

    pkg_bookstore_txn.place_order(v_c, v_m, v_b, 2, 10, 'MOMO'); 
    pkg_bookstore_txn.restock_book(v_m, v_b, 5);                 
END;
/

SELECT order_id, customer_id, payment_method, status, total_amount FROM orders ORDER BY order_id DESC FETCH FIRST 3 ROWS ONLY;
SELECT audit_id, changed_by, action, table_name, record_id, new_value FROM audit_log ORDER BY audit_id DESC FETCH FIRST 3 ROWS ONLY;