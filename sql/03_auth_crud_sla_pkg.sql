-- ============================================================================
-- 03_auth_crud_sla_pkg.sql
-- Authentication, Role Checks, CRUD Procedures & SLA Business Rules
-- ============================================================================

CREATE OR REPLACE PACKAGE pkg_auth AS
    PROCEDURE authenticate_user(
        p_username      IN  VARCHAR2,
        p_password_hash IN  VARCHAR2,
        o_user_id       OUT NUMBER,
        o_user_role     OUT VARCHAR2,
        o_full_name     OUT VARCHAR2,
        o_entity_id     OUT NUMBER
    );

    PROCEDURE assert_role(
        p_user_id      IN NUMBER,
        p_allowed_role IN VARCHAR2
    );
END pkg_auth;
/

CREATE OR REPLACE PACKAGE BODY pkg_auth AS
    PROCEDURE authenticate_user(
        p_username      IN  VARCHAR2,
        p_password_hash IN  VARCHAR2,
        o_user_id       OUT NUMBER,
        o_user_role     OUT VARCHAR2,
        o_full_name     OUT VARCHAR2,
        o_entity_id     OUT NUMBER
    ) IS
        v_status app_users.account_status%TYPE;
        v_hash   app_users.password_hash%TYPE;
    BEGIN
        SELECT user_id, user_role, full_name, account_status, password_hash
        INTO o_user_id, o_user_role, o_full_name, v_status, v_hash
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));

        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Login Blocked: Account status is ' || v_status || '.');
        END IF;

        IF v_hash <> p_password_hash THEN
            RAISE_APPLICATION_ERROR(-20001, 'Login Failed: Invalid credentials.');
        END IF;

        UPDATE app_users SET last_login_at = SYSTIMESTAMP WHERE user_id = o_user_id;

        o_entity_id := NULL;
        IF o_user_role = 'SELLER' THEN
            SELECT seller_id INTO o_entity_id FROM sellers WHERE user_id = o_user_id;
        ELSIF o_user_role = 'CUSTOMER' THEN
            SELECT customer_id INTO o_entity_id FROM customers WHERE user_id = o_user_id;
        ELSIF o_user_role = 'COURIER' THEN
            SELECT courier_id INTO o_entity_id FROM courier_partners WHERE user_id = o_user_id;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'Login Failed: User not found.');
    END authenticate_user;

    PROCEDURE assert_role(
        p_user_id      IN NUMBER,
        p_allowed_role IN VARCHAR2
    ) IS
        v_role   app_users.user_role%TYPE;
        v_status app_users.account_status%TYPE;
    BEGIN
        SELECT user_role, account_status
        INTO v_role, v_status
        FROM app_users
        WHERE user_id = p_user_id;

        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: User account is ' || v_status || '.');
        END IF;

        IF v_role <> 'ADMIN' AND v_role <> p_allowed_role THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: Role ' || v_role || ' is not permitted for ' || p_allowed_role || ' action.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: Invalid user_id ' || p_user_id);
    END assert_role;
END pkg_auth;
/

CREATE OR REPLACE PACKAGE pkg_crud_ops AS
    PROCEDURE create_product(
        p_actor_user_id IN NUMBER,
        p_seller_id     IN NUMBER,
        p_category_id   IN NUMBER,
        p_weight_g      IN NUMBER,
        p_unit_price    IN NUMBER,
        o_product_id    OUT NUMBER
    );

    PROCEDURE update_product_price_weight(
        p_actor_user_id IN NUMBER,
        p_product_id    IN NUMBER,
        p_weight_g      IN NUMBER,
        p_unit_price    IN NUMBER
    );

    PROCEDURE place_order(
        p_actor_user_id IN NUMBER,
        p_customer_id   IN NUMBER,
        p_product_id    IN NUMBER,
        p_seller_id     IN NUMBER,
        p_promised_days IN NUMBER DEFAULT 5,
        o_order_id      OUT NUMBER
    );

    PROCEDURE submit_review(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_review_score  IN NUMBER,
        p_comment       IN VARCHAR2
    );

    PROCEDURE set_user_status(
        p_actor_user_id IN NUMBER,
        p_target_uid    IN NUMBER,
        p_new_status    IN VARCHAR2
    );
END pkg_crud_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_crud_ops AS
    PROCEDURE create_product(
        p_actor_user_id IN NUMBER,
        p_seller_id     IN NUMBER,
        p_category_id   IN NUMBER,
        p_weight_g      IN NUMBER,
        p_unit_price    IN NUMBER,
        o_product_id    OUT NUMBER
    ) IS
        v_s_status sellers.seller_status%TYPE;
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'SELLER');

        SELECT seller_status INTO v_s_status FROM sellers WHERE seller_id = p_seller_id;
        IF v_s_status = 'SUSPENDED' THEN
            RAISE_APPLICATION_ERROR(-20002, 'Rule Violation: Suspended sellers cannot list new products.');
        END IF;

        IF p_weight_g <= 0 OR p_unit_price <= 0 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Validation Error: Weight and price must be greater than zero.');
        END IF;

        INSERT INTO products (external_prod_key, category_id, weight_g, unit_price)
        VALUES ('PRD-' || SYS_GUID(), p_category_id, p_weight_g, p_unit_price)
        RETURNING product_id INTO o_product_id;
    END create_product;

    PROCEDURE update_product_price_weight(
        p_actor_user_id IN NUMBER,
        p_product_id    IN NUMBER,
        p_weight_g      IN NUMBER,
        p_unit_price    IN NUMBER
    ) IS
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'SELLER');

        IF p_weight_g <= 0 OR p_unit_price <= 0 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Validation Error: Weight and price must be positive.');
        END IF;

        UPDATE products
        SET weight_g = p_weight_g, unit_price = p_unit_price
        WHERE product_id = p_product_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Product not found: ' || p_product_id);
        END IF;
    END update_product_price_weight;

    PROCEDURE place_order(
        p_actor_user_id IN NUMBER,
        p_customer_id   IN NUMBER,
        p_product_id    IN NUMBER,
        p_seller_id     IN NUMBER,
        p_promised_days IN NUMBER DEFAULT 5,
        o_order_id      OUT NUMBER
    ) IS
        v_s_status sellers.seller_status%TYPE;
        v_price    products.unit_price%TYPE;
        v_weight   products.weight_g%TYPE;
        v_freight  NUMBER(12, 2);
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'CUSTOMER');

        SELECT seller_status INTO v_s_status FROM sellers WHERE seller_id = p_seller_id;
        IF v_s_status = 'SUSPENDED' THEN
            RAISE_APPLICATION_ERROR(-20002, 'Order Blocked: Selected seller is currently SUSPENDED.');
        END IF;

        SELECT unit_price, weight_g INTO v_price, v_weight
        FROM products WHERE product_id = p_product_id;

        v_freight := ROUND(GREATEST(5, (v_weight / 1000) * 1.5), 2);

        INSERT INTO orders (
            external_order_key, customer_id, order_status,
            purchase_timestamp, payment_approved_at, promised_delivery_date
        )
        VALUES (
            'ORD-' || SYS_GUID(), p_customer_id, 'PAID',
            SYSTIMESTAMP, SYSTIMESTAMP, TRUNC(SYSDATE) + GREATEST(1, p_promised_days)
        )
        RETURNING order_id INTO o_order_id;

        INSERT INTO order_items (
            order_id, item_sequence, product_id, seller_id,
            price, freight_value, handover_deadline
        )
        VALUES (
            o_order_id, 1, p_product_id, p_seller_id,
            v_price, v_freight, SYSTIMESTAMP + INTERVAL '48' HOUR
        );

        INSERT INTO shipments (order_id) VALUES (o_order_id);
    END place_order;

    PROCEDURE submit_review(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_review_score  IN NUMBER,
        p_comment       IN VARCHAR2
    ) IS
        v_status orders.order_status%TYPE;
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'CUSTOMER');

        IF p_review_score NOT BETWEEN 1 AND 5 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Rating must be between 1 and 5.');
        END IF;

        SELECT order_status INTO v_status FROM orders WHERE order_id = p_order_id;
        IF v_status NOT IN ('DELIVERED', 'DELAYED') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Cannot review an order before delivery.');
        END IF;

        MERGE INTO order_reviews r
        USING (SELECT p_order_id AS oid FROM dual) src
        ON (r.order_id = src.oid)
        WHEN MATCHED THEN
            UPDATE SET r.review_score = p_review_score, r.review_comment = p_comment
        WHEN NOT MATCHED THEN
            INSERT (order_id, review_score, review_comment)
            VALUES (p_order_id, p_review_score, p_comment);
    END submit_review;

    PROCEDURE set_user_status(
        p_actor_user_id IN NUMBER,
        p_target_uid    IN NUMBER,
        p_new_status    IN VARCHAR2
    ) IS
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'ADMIN');

        IF p_new_status NOT IN ('ACTIVE', 'INACTIVE', 'SUSPENDED') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Invalid account status: ' || p_new_status);
        END IF;

        UPDATE app_users SET account_status = p_new_status WHERE user_id = p_target_uid;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20005, 'User not found: ' || p_target_uid);
        END IF;
    END set_user_status;
END pkg_crud_ops;
/

CREATE OR REPLACE PACKAGE pkg_sla_ops AS
    PROCEDURE assign_courier_to_order(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_courier_id    IN NUMBER
    );

    PROCEDURE confirm_carrier_pickup(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_pickup_ts     IN TIMESTAMP DEFAULT SYSTIMESTAMP
    );

    PROCEDURE record_customer_delivery(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_delivery_ts   IN TIMESTAMP DEFAULT SYSTIMESTAMP
    );

    PROCEDURE withdraw_seller_payout(
        p_actor_user_id IN NUMBER,
        p_seller_id     IN NUMBER,
        p_amount        IN NUMBER
    );

    PROCEDURE reinstate_seller(
        p_actor_user_id IN NUMBER,
        p_seller_id     IN NUMBER
    );
END pkg_sla_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_sla_ops AS
    PROCEDURE assign_courier_to_order(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_courier_id    IN NUMBER
    ) IS
        v_max_wt   courier_partners.max_weight_g%TYPE;
        v_veh_type courier_partners.vehicle_type%TYPE;
        v_tot_wt   NUMBER;
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'OFFICER');

        SELECT max_weight_g, vehicle_type
        INTO v_max_wt, v_veh_type
        FROM courier_partners
        WHERE courier_id = p_courier_id AND courier_status = 'ACTIVE';

        SELECT NVL(SUM(p.weight_g), 0)
        INTO v_tot_wt
        FROM order_items oi
        JOIN products p ON p.product_id = oi.product_id
        WHERE oi.order_id = p_order_id;

        IF v_veh_type = 'MOTORBIKE' AND v_tot_wt > LEAST(v_max_wt, 20000) THEN
            RAISE_APPLICATION_ERROR(-20003, 'Rule Violation: Package weight (' || v_tot_wt || 'g) exceeds 20,000g motorbike limit.');
        ELSIF v_tot_wt > v_max_wt THEN
            RAISE_APPLICATION_ERROR(-20003, 'Rule Violation: Package weight (' || v_tot_wt || 'g) exceeds courier limit (' || v_max_wt || 'g).');
        END IF;

        UPDATE shipments SET courier_id = p_courier_id WHERE order_id = p_order_id;
        UPDATE orders SET order_status = 'IN_TRANSIT' WHERE order_id = p_order_id;
    END assign_courier_to_order;

    PROCEDURE confirm_carrier_pickup(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_pickup_ts     IN TIMESTAMP DEFAULT SYSTIMESTAMP
    ) IS
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'COURIER');
        UPDATE shipments SET carrier_handover_at = p_pickup_ts WHERE order_id = p_order_id;
        UPDATE orders SET order_status = 'IN_TRANSIT' WHERE order_id = p_order_id;
    END confirm_carrier_pickup;

    PROCEDURE record_customer_delivery(
        p_actor_user_id IN NUMBER,
        p_order_id      IN NUMBER,
        p_delivery_ts   IN TIMESTAMP DEFAULT SYSTIMESTAMP
    ) IS
        v_promised DATE;
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'COURIER');
        SELECT promised_delivery_date INTO v_promised FROM orders WHERE order_id = p_order_id;

        UPDATE shipments SET actual_delivery_at = p_delivery_ts WHERE order_id = p_order_id;
        UPDATE orders
        SET order_status = CASE WHEN TRUNC(p_delivery_ts) > v_promised THEN 'DELAYED' ELSE 'DELIVERED' END
        WHERE order_id = p_order_id;
    END record_customer_delivery;

    PROCEDURE withdraw_seller_payout(
        p_actor_user_id IN NUMBER,
        p_seller_id     IN NUMBER,
        p_amount        IN NUMBER
    ) IS
        v_status  sellers.seller_status%TYPE;
        v_balance sellers.payout_balance%TYPE;
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'SELLER');
        SELECT seller_status, payout_balance INTO v_status, v_balance FROM sellers WHERE seller_id = p_seller_id;

        IF v_status = 'SUSPENDED' THEN
            RAISE_APPLICATION_ERROR(-20004, 'Payout Frozen: Seller account is SUSPENDED.');
        END IF;

        IF p_amount <= 0 OR p_amount > v_balance THEN
            RAISE_APPLICATION_ERROR(-20004, 'Invalid withdrawal amount.');
        END IF;

        UPDATE sellers SET payout_balance = payout_balance - p_amount WHERE seller_id = p_seller_id;
    END withdraw_seller_payout;

    PROCEDURE reinstate_seller(
        p_actor_user_id IN NUMBER,
        p_seller_id     IN NUMBER
    ) IS
    BEGIN
        pkg_auth.assert_role(p_actor_user_id, 'ADMIN');
        UPDATE sellers SET seller_status = 'ACTIVE', monthly_strikes = 0 WHERE seller_id = p_seller_id;
    END reinstate_seller;
END pkg_sla_ops;
/