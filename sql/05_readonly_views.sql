-- ============================================================================
-- 05_readonly_views.sql
-- Read-Only Views for Analytics, Role Dashboards & AI Chat ("Ask Your System")
-- ============================================================================

CREATE OR REPLACE VIEW v_seller_sla_summary AS
SELECT
    s.seller_id,
    s.shop_name,
    s.city AS seller_city,
    s.state_code AS seller_state,
    s.seller_status,
    s.monthly_strikes,
    s.payout_balance,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    SUM(CASE WHEN sh.seller_late_flag = 'YES' THEN 1 ELSE 0 END) AS late_handovers,
    NVL((SELECT SUM(amount) FROM sla_penalties_and_vouchers p WHERE p.seller_id = s.seller_id AND p.record_type = 'SELLER_STRIKE_FINE'), 0) AS total_fines
FROM sellers s
LEFT JOIN order_items oi ON oi.seller_id = s.seller_id
LEFT JOIN shipments sh ON sh.order_id = oi.order_id
GROUP BY s.seller_id, s.shop_name, s.city, s.state_code, s.seller_status, s.monthly_strikes, s.payout_balance;

CREATE OR REPLACE VIEW v_delivery_delay_stats AS
SELECT
    pc.category_name,
    c.state_code AS buyer_state,
    s.state_code AS seller_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(AVG(CASE
        WHEN sh.actual_delivery_at IS NOT NULL AND o.purchase_timestamp IS NOT NULL
        THEN CAST(sh.actual_delivery_at AS DATE) - CAST(o.purchase_timestamp AS DATE)
    END), 2) AS avg_delivery_days,
    SUM(CASE WHEN sh.buyer_late_flag = 'YES' OR (sh.actual_delivery_at IS NOT NULL AND TRUNC(sh.actual_delivery_at) > o.promised_delivery_date) THEN 1 ELSE 0 END) AS late_orders,
    ROUND(AVG(r.review_score), 2) AS avg_review_score
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
JOIN sellers s ON s.seller_id = oi.seller_id
JOIN products p ON p.product_id = oi.product_id
JOIN product_categories pc ON pc.category_id = p.category_id
LEFT JOIN shipments sh ON sh.order_id = o.order_id
LEFT JOIN order_reviews r ON r.order_id = o.order_id
GROUP BY pc.category_name, c.state_code, s.state_code;

CREATE OR REPLACE VIEW v_monthly_fulfillment_trends AS
SELECT
    TO_CHAR(o.purchase_timestamp, 'YYYY-MM') AS order_month,
    TO_CHAR(o.purchase_timestamp, 'Day') AS order_day_name,
    COUNT(DISTINCT o.order_id) AS order_count,
    ROUND(AVG(CASE
        WHEN o.payment_approved_at IS NOT NULL AND sh.carrier_handover_at IS NOT NULL
        THEN (CAST(sh.carrier_handover_at AS DATE) - CAST(o.payment_approved_at AS DATE)) * 24
    END), 2) AS avg_handover_hours,
    ROUND(AVG(CASE
        WHEN sh.carrier_handover_at IS NOT NULL AND sh.actual_delivery_at IS NOT NULL
        THEN CAST(sh.actual_delivery_at AS DATE) - CAST(sh.carrier_handover_at AS DATE)
    END), 2) AS avg_transit_days
FROM orders o
LEFT JOIN shipments sh ON sh.order_id = o.order_id
GROUP BY TO_CHAR(o.purchase_timestamp, 'YYYY-MM'), TO_CHAR(o.purchase_timestamp, 'Day');

CREATE OR REPLACE VIEW v_order_tracking_summary AS
SELECT
    o.order_id,
    o.customer_id,
    oi.seller_id,
    sh.courier_id,
    o.order_status,
    o.purchase_timestamp,
    o.promised_delivery_date,
    sh.carrier_handover_at,
    sh.actual_delivery_at,
    sh.predicted_transit_days,
    sh.delay_risk_flag,
    sh.seller_late_flag,
    sh.buyer_late_flag,
    ROUND(SUM(oi.price + oi.freight_value), 2) AS order_total
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
LEFT JOIN shipments sh ON sh.order_id = o.order_id
GROUP BY
    o.order_id, o.customer_id, oi.seller_id, sh.courier_id, o.order_status,
    o.purchase_timestamp, o.promised_delivery_date, sh.carrier_handover_at,
    sh.actual_delivery_at, sh.predicted_transit_days, sh.delay_risk_flag,
    sh.seller_late_flag, sh.buyer_late_flag;

CREATE OR REPLACE VIEW v_etl_reject_summary AS
SELECT
    reject_reason,
    COUNT(*) AS rejected_count,
    MAX(rejected_at) AS last_rejected_at
FROM etl_rejected_records
GROUP BY reject_reason;