-- ============================================================================
-- 02_etl_cleaning.sql
-- Staging ETL using BULK COLLECT + FORALL + Quarantine Reporting
-- ============================================================================

CREATE OR REPLACE PACKAGE pkg_etl_olist AS
    PROCEDURE run_etl_cleaning(
        p_actor_user_id IN NUMBER,
        p_batch_limit   IN PLS_INTEGER DEFAULT 500
    );

    PROCEDURE print_etl_report;
END pkg_etl_olist;
/

CREATE OR REPLACE PACKAGE BODY pkg_etl_olist AS
    PROCEDURE run_etl_cleaning(
        p_actor_user_id IN NUMBER,
        p_batch_limit   IN PLS_INTEGER DEFAULT 500
    ) IS
        CURSOR c_stg IS
            SELECT * FROM stg_olist_orders;

        TYPE t_stg_tab IS TABLE OF stg_olist_orders%ROWTYPE;
        v_rows t_stg_tab;

        TYPE t_rej_order_id IS TABLE OF etl_rejected_records.raw_order_id%TYPE;
        TYPE t_rej_reason   IS TABLE OF etl_rejected_records.reject_reason%TYPE;
        TYPE t_rej_summary  IS TABLE OF etl_rejected_records.raw_payload_summary%TYPE;

        v_rej_ids      t_rej_order_id := t_rej_order_id();
        v_rej_reasons  t_rej_reason   := t_rej_reason();
        v_rej_sums     t_rej_summary  := t_rej_summary();

        v_loaded_cnt   NUMBER := 0;
        v_rejected_cnt NUMBER := 0;

        v_price        NUMBER;
        v_freight      NUMBER;
        v_weight       NUMBER;
        v_purch_ts     TIMESTAMP;
        v_appr_ts      TIMESTAMP;
        v_hand_ts      TIMESTAMP;
        v_deliv_ts     TIMESTAMP;
        v_est_dt       DATE;
        v_reason       VARCHAR2(400);
        v_cat_id       NUMBER;
        v_cust_id      NUMBER;
        v_seller_id    NUMBER;
        v_prod_id      NUMBER;
        v_order_id     NUMBER;
        v_seq          NUMBER;
        v_score        NUMBER;
    BEGIN
        OPEN c_stg;
        LOOP
            FETCH c_stg BULK COLLECT INTO v_rows LIMIT p_batch_limit;
            EXIT WHEN v_rows.COUNT = 0;

            v_rej_ids.DELETE;
            v_rej_reasons.DELETE;
            v_rej_sums.DELETE;

            FOR i IN 1 .. v_rows.COUNT LOOP
                v_reason := NULL;

                IF v_rows(i).raw_order_id IS NULL OR v_rows(i).raw_customer_id IS NULL OR v_rows(i).raw_seller_id IS NULL THEN
                    v_reason := 'MISSING_REQUIRED_ID';
                END IF;

                IF v_reason IS NULL THEN
                    BEGIN
                        v_price   := TO_NUMBER(v_rows(i).raw_price);
                        v_freight := NVL(TO_NUMBER(v_rows(i).raw_freight), 0);
                        v_weight  := TO_NUMBER(v_rows(i).raw_weight_g);
                        IF v_price <= 0 OR v_freight < 0 OR v_weight <= 0 THEN
                            v_reason := 'INVALID_NUMERIC_PRICE_OR_WEIGHT';
                        END IF;
                    EXCEPTION
                        WHEN OTHERS THEN
                            v_reason := 'NON_NUMERIC_PRICE_FREIGHT_OR_WEIGHT';
                    END;
                END IF;

                IF v_reason IS NULL THEN
                    BEGIN
                        v_purch_ts := TO_TIMESTAMP(SUBSTR(v_rows(i).raw_purchase_ts, 1, 19), 'YYYY-MM-DD HH24:MI:SS');
                        v_est_dt   := TO_DATE(SUBSTR(v_rows(i).raw_estimated_ts, 1, 10), 'YYYY-MM-DD');

                        v_appr_ts := CASE WHEN v_rows(i).raw_approved_ts IS NOT NULL
                                          THEN TO_TIMESTAMP(SUBSTR(v_rows(i).raw_approved_ts, 1, 19), 'YYYY-MM-DD HH24:MI:SS') END;
                        v_hand_ts := CASE WHEN v_rows(i).raw_handover_ts IS NOT NULL
                                          THEN TO_TIMESTAMP(SUBSTR(v_rows(i).raw_handover_ts, 1, 19), 'YYYY-MM-DD HH24:MI:SS') END;
                        v_deliv_ts := CASE WHEN v_rows(i).raw_delivered_ts IS NOT NULL
                                           THEN TO_TIMESTAMP(SUBSTR(v_rows(i).raw_delivered_ts, 1, 19), 'YYYY-MM-DD HH24:MI:SS') END;

                        IF v_appr_ts IS NOT NULL AND v_appr_ts < v_purch_ts THEN
                            v_reason := 'APPROVED_BEFORE_PURCHASE';
                        ELSIF v_deliv_ts IS NOT NULL AND v_deliv_ts < v_purch_ts THEN
                            v_reason := 'DELIVERED_BEFORE_PURCHASE';
                        ELSIF v_hand_ts IS NOT NULL AND v_deliv_ts IS NOT NULL AND v_deliv_ts < v_hand_ts THEN
                            v_reason := 'DELIVERED_BEFORE_CARRIER_HANDOVER';
                        END IF;
                    EXCEPTION
                        WHEN OTHERS THEN
                            v_reason := 'INVALID_DATE_OR_TIMESTAMP_FORMAT';
                    END;
                END IF;

                IF v_reason IS NOT NULL THEN
                    v_rej_ids.EXTEND;
                    v_rej_reasons.EXTEND;
                    v_rej_sums.EXTEND;
                    v_rej_ids(v_rej_ids.COUNT)         := v_rows(i).raw_order_id;
                    v_rej_reasons(v_rej_reasons.COUNT) := v_reason;
                    v_rej_sums(v_rej_sums.COUNT)       := SUBSTR(
                        'Cust=' || v_rows(i).raw_customer_id ||
                        '|Seller=' || v_rows(i).raw_seller_id ||
                        '|Price=' || v_rows(i).raw_price ||
                        '|Weight=' || v_rows(i).raw_weight_g ||
                        '|Deliv=' || v_rows(i).raw_delivered_ts, 1, 1000
                    );
                    v_rejected_cnt := v_rejected_cnt + 1;
                ELSE
                    BEGIN
                        SELECT category_id INTO v_cat_id
                        FROM product_categories
                        WHERE category_name = NVL(TRIM(v_rows(i).raw_category), 'general');
                    EXCEPTION
                        WHEN NO_DATA_FOUND THEN
                            INSERT INTO product_categories (category_name)
                            VALUES (NVL(TRIM(v_rows(i).raw_category), 'general'))
                            RETURNING category_id INTO v_cat_id;
                    END;

                    BEGIN
                        SELECT product_id INTO v_prod_id
                        FROM products
                        WHERE external_prod_key = v_rows(i).raw_product_id;
                    EXCEPTION
                        WHEN NO_DATA_FOUND THEN
                            INSERT INTO products (external_prod_key, category_id, weight_g, unit_price)
                            VALUES (v_rows(i).raw_product_id, v_cat_id, v_weight, v_price)
                            RETURNING product_id INTO v_prod_id;
                    END;

                    BEGIN
                        SELECT customer_id INTO v_cust_id
                        FROM customers
                        WHERE external_cust_key = v_rows(i).raw_customer_id;
                    EXCEPTION
                        WHEN NO_DATA_FOUND THEN
                            DECLARE v_uid NUMBER;
                            BEGIN
                                INSERT INTO app_users (username, password_hash, full_name, email, user_role, account_status)
                                VALUES (
                                    'c_' || SUBSTR(v_rows(i).raw_customer_id, 1, 20),
                                    '4444c1d4c3b2a1908f7e6d5c4b3a291807f6e5d4c3b2a1908f7e6d5c4b3a2918',
                                    'Buyer_' || SUBSTR(v_rows(i).raw_customer_id, 1, 12),
                                    'c_' || v_rows(i).raw_customer_id || '@market.local',
                                    'CUSTOMER',
                                    'ACTIVE'
                                ) RETURNING user_id INTO v_uid;

                                INSERT INTO customers (user_id, external_cust_key, city, state_code)
                                VALUES (
                                    v_uid,
                                    v_rows(i).raw_customer_id,
                                    NVL(v_rows(i).raw_customer_city, 'Unknown'),
                                    NVL(SUBSTR(v_rows(i).raw_customer_state, 1, 10), 'XX')
                                ) RETURNING customer_id INTO v_cust_id;
                            END;
                    END;

                    BEGIN
                        SELECT seller_id INTO v_seller_id
                        FROM sellers
                        WHERE external_seller_key = v_rows(i).raw_seller_id;
                    EXCEPTION
                        WHEN NO_DATA_FOUND THEN
                            DECLARE v_suid NUMBER;
                            BEGIN
                                INSERT INTO app_users (username, password_hash, full_name, email, user_role, account_status)
                                VALUES (
                                    's_' || SUBSTR(v_rows(i).raw_seller_id, 1, 20),
                                    '2222c1d4c3b2a1908f7e6d5c4b3a291807f6e5d4c3b2a1908f7e6d5c4b3a2918',
                                    'Seller_' || SUBSTR(v_rows(i).raw_seller_id, 1, 12),
                                    's_' || v_rows(i).raw_seller_id || '@market.local',
                                    'SELLER',
                                    'ACTIVE'
                                ) RETURNING user_id INTO v_suid;

                                INSERT INTO sellers (user_id, external_seller_key, shop_name, city, state_code, payout_balance)
                                VALUES (
                                    v_suid,
                                    v_rows(i).raw_seller_id,
                                    'Shop_' || SUBSTR(v_rows(i).raw_seller_id, 1, 10),
                                    NVL(v_rows(i).raw_seller_city, 'Unknown'),
                                    NVL(SUBSTR(v_rows(i).raw_seller_state, 1, 10), 'XX'),
                                    10000
                                ) RETURNING seller_id INTO v_seller_id;
                            END;
                    END;

                    BEGIN
                        SELECT order_id INTO v_order_id
                        FROM orders
                        WHERE external_order_key = v_rows(i).raw_order_id;
                    EXCEPTION
                        WHEN NO_DATA_FOUND THEN
                            INSERT INTO orders (
                                external_order_key, customer_id, order_status,
                                purchase_timestamp, payment_approved_at, promised_delivery_date
                            )
                            VALUES (
                                v_rows(i).raw_order_id, v_cust_id,
                                CASE
                                    WHEN v_deliv_ts IS NOT NULL AND TRUNC(v_deliv_ts) > v_est_dt THEN 'DELAYED'
                                    WHEN v_deliv_ts IS NOT NULL THEN 'DELIVERED'
                                    WHEN v_hand_ts IS NOT NULL THEN 'IN_TRANSIT'
                                    WHEN v_appr_ts IS NOT NULL THEN 'PAID'
                                    ELSE 'CREATED'
                                END,
                                v_purch_ts, v_appr_ts, v_est_dt
                            ) RETURNING order_id INTO v_order_id;

                            INSERT INTO shipments (order_id, carrier_handover_at, actual_delivery_at)
                            VALUES (v_order_id, v_hand_ts, v_deliv_ts);
                    END;

                    SELECT NVL(MAX(item_sequence), 0) + 1 INTO v_seq
                    FROM order_items WHERE order_id = v_order_id;

                    INSERT INTO order_items (
                        order_id, item_sequence, product_id, seller_id,
                        price, freight_value, handover_deadline
                    )
                    VALUES (
                        v_order_id, v_seq, v_prod_id, v_seller_id,
                        v_price, v_freight,
                        CASE WHEN v_appr_ts IS NOT NULL THEN v_appr_ts + INTERVAL '48' HOUR END
                    );

                    BEGIN
                        v_score := TO_NUMBER(v_rows(i).raw_review_score);
                        IF v_score BETWEEN 1 AND 5 THEN
                            INSERT INTO order_reviews (order_id, review_score)
                            SELECT v_order_id, v_score FROM dual
                            WHERE NOT EXISTS (SELECT 1 FROM order_reviews WHERE order_id = v_order_id);
                        END IF;
                    EXCEPTION
                        WHEN OTHERS THEN NULL;
                    END;

                    v_loaded_cnt := v_loaded_cnt + 1;
                END IF;
            END LOOP;

            IF v_rej_ids.COUNT > 0 THEN
                FORALL j IN 1 .. v_rej_ids.COUNT
                    INSERT INTO etl_rejected_records (raw_order_id, reject_reason, raw_payload_summary)
                    VALUES (v_rej_ids(j), v_rej_reasons(j), v_rej_sums(j));
            END IF;

            COMMIT;
        END LOOP;
        CLOSE c_stg;

        DBMS_OUTPUT.PUT_LINE('ETL Complete -> Clean Loaded: ' || v_loaded_cnt || ' | Rejected Quarantined: ' || v_rejected_cnt);
    END run_etl_cleaning;

    PROCEDURE print_etl_report IS
        v_stg_total NUMBER;
        v_clean_ord NUMBER;
        v_rej_total NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_stg_total FROM stg_olist_orders;
        SELECT COUNT(*) INTO v_clean_ord FROM orders;
        SELECT COUNT(*) INTO v_rej_total FROM etl_rejected_records;

        DBMS_OUTPUT.PUT_LINE('=== ETL SUMMARY REPORT ===');
        DBMS_OUTPUT.PUT_LINE('Staging rows: ' || v_stg_total || ' | Clean orders: ' || v_clean_ord || ' | Rejected rows: ' || v_rej_total);
        FOR r IN (
            SELECT reject_reason, COUNT(*) AS cnt
            FROM etl_rejected_records
            GROUP BY reject_reason
            ORDER BY cnt DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(' - ' || r.reject_reason || ': ' || r.cnt);
        END LOOP;
    END print_etl_report;
END pkg_etl_olist;
/