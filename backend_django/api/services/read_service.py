"""Role-scoped read queries against Oracle tables and views."""
from __future__ import annotations

from typing import Any

from api.services import oracle_service


def _safe_limit(raw: Any, default: int = 200, max_limit: int = 1000) -> int:
    try:
        val = int(raw)
        if val <= 0:
            return default
        return min(val, max_limit)
    except (TypeError, ValueError):
        return default


def _empty_overview() -> dict[str, Any]:
    return {
        'total_orders': 0,
        'late_orders': 0,
        'late_rate': 0,
        'total_strikes': 0,
        'total_fines': 0,
        'buyer_vouchers': 0,
        'delay_risk_warnings': 0,
    }


def get_overview(user: dict[str, Any]) -> dict[str, Any]:
    """Return role-scoped KPI summary from Oracle views and ledger tables."""
    role = user['user_role']
    entity_id = user.get('entity_id')

    if role not in ('ADMIN', 'OFFICER') and entity_id is None:
        return _empty_overview()

    if role in ('ADMIN', 'OFFICER'):
        order_where = '1 = 1'
        ledger_where = '1 = 1'
        params: dict[str, Any] = {}
    elif role == 'SELLER':
        order_where = 'v.seller_id = :eid'
        ledger_where = 'l.seller_id = :eid'
        params = {'eid': int(entity_id)}
    elif role == 'CUSTOMER':
        order_where = 'v.customer_id = :eid'
        ledger_where = 'l.customer_id = :eid'
        params = {'eid': int(entity_id)}
    else:  # COURIER
        order_where = 'v.courier_id = :eid'
        ledger_where = '1 = 0'
        params = {'eid': int(entity_id)}

    order_row = oracle_service.fetch_one(
        f"""
        SELECT
            COUNT(DISTINCT v.order_id) AS total_orders,
            COUNT(DISTINCT CASE
                WHEN v.order_status = 'DELAYED'
                  OR v.buyer_late_flag = 'YES'
                  OR v.seller_late_flag = 'YES'
                THEN v.order_id
            END) AS late_orders,
            COUNT(DISTINCT CASE WHEN v.delay_risk_flag = 'DELAY_RISK_WARNING' THEN v.order_id END) AS delay_risk_warnings
        FROM v_order_tracking_summary v
        WHERE {order_where}
        """,
        params,
    ) or {}

    ledger_row = oracle_service.fetch_one(
        f"""
        SELECT
            NVL(SUM(CASE WHEN l.strike_delta > 0 THEN l.strike_delta ELSE 0 END), 0) AS total_strikes,
            NVL(SUM(CASE WHEN l.record_type = 'SELLER_STRIKE_FINE' THEN l.amount ELSE 0 END), 0) AS total_fines,
            NVL(SUM(CASE WHEN l.record_type = 'BUYER_DELAY_VOUCHER' THEN 1 ELSE 0 END), 0) AS buyer_vouchers
        FROM sla_penalties_and_vouchers l
        WHERE {ledger_where}
        """,
        params,
    ) or {}

    total_orders = int(order_row.get('total_orders') or 0)
    late_orders = int(order_row.get('late_orders') or 0)
    late_rate = round((late_orders * 100.0) / total_orders, 1) if total_orders > 0 else 0

    return {
        'total_orders': total_orders,
        'late_orders': late_orders,
        'late_rate': late_rate,
        'total_strikes': int(ledger_row.get('total_strikes') or 0),
        'total_fines': float(ledger_row.get('total_fines') or 0),
        'buyer_vouchers': int(ledger_row.get('buyer_vouchers') or 0),
        'delay_risk_warnings': int(order_row.get('delay_risk_warnings') or 0),
    }


def get_orders(user: dict[str, Any], limit: int = 200) -> list[dict[str, Any]]:
    """Return role-scoped orders and shipment tracking rows."""
    role = user['user_role']
    entity_id = user.get('entity_id')
    safe_lim = _safe_limit(limit)

    if role not in ('ADMIN', 'OFFICER') and entity_id is None:
        return []

    params: dict[str, Any] = {'lim': safe_lim}
    if role in ('ADMIN', 'OFFICER'):
        where_clause = '1 = 1'
    elif role == 'SELLER':
        where_clause = 'oi.seller_id = :eid'
        params['eid'] = int(entity_id)
    elif role == 'CUSTOMER':
        where_clause = 'o.customer_id = :eid'
        params['eid'] = int(entity_id)
    else:  # COURIER
        where_clause = 'sh.courier_id = :eid'
        params['eid'] = int(entity_id)

    rows = oracle_service.fetch_all(
        f"""
        SELECT
            o.order_id,
            o.customer_id,
            cu.full_name AS customer_name,
            oi.seller_id,
            s.shop_name AS seller_name,
            COALESCE(p.external_prod_key, pc.category_name || ' #' || p.product_id) AS product_name,
            o.order_status AS status,
            CASE
                WHEN sh.actual_delivery_at IS NOT NULL THEN o.order_status
                WHEN sh.carrier_handover_at IS NOT NULL THEN 'IN_TRANSIT'
                WHEN sh.courier_id IS NOT NULL THEN 'COURIER_ASSIGNED'
                ELSE o.order_status
            END AS shipment_status,
            o.purchase_timestamp AS placed_at,
            o.promised_delivery_date AS promised_at,
            sh.actual_delivery_at AS delivered_at,
            ROUND(oi.price + oi.freight_value, 2) AS total_amount,
            cp.company_name AS courier_name,
            sh.delay_risk_flag AS delay_risk
        FROM orders o
        JOIN customers c ON c.customer_id = o.customer_id
        JOIN app_users cu ON cu.user_id = c.user_id
        JOIN order_items oi ON oi.order_id = o.order_id
        JOIN sellers s ON s.seller_id = oi.seller_id
        JOIN products p ON p.product_id = oi.product_id
        JOIN product_categories pc ON pc.category_id = p.category_id
        LEFT JOIN shipments sh ON sh.order_id = o.order_id
        LEFT JOIN courier_partners cp ON cp.courier_id = sh.courier_id
        WHERE {where_clause}
        ORDER BY o.order_id DESC, oi.item_sequence ASC
        FETCH FIRST :lim ROWS ONLY
        """,
        params,
    )
    for row in rows:
        if row.get('order_id') is not None:
            row['order_id'] = int(row['order_id'])
        if row.get('customer_id') is not None:
            row['customer_id'] = int(row['customer_id'])
        if row.get('seller_id') is not None:
            row['seller_id'] = int(row['seller_id'])
    return rows


def get_sla_ledger(user: dict[str, Any], limit: int = 200) -> list[dict[str, Any]]:
    """Return role-scoped SLA strikes, fines, risk alerts, and buyer vouchers."""
    role = user['user_role']
    entity_id = user.get('entity_id')
    safe_lim = _safe_limit(limit)

    if role not in ('ADMIN', 'OFFICER') and entity_id is None:
        return []

    params: dict[str, Any] = {'lim': safe_lim}
    if role in ('ADMIN', 'OFFICER'):
        where_clause = '1 = 1'
    elif role == 'SELLER':
        where_clause = 'l.seller_id = :eid'
        params['eid'] = int(entity_id)
    else:  # CUSTOMER
        where_clause = 'l.customer_id = :eid'
        params['eid'] = int(entity_id)

    rows = oracle_service.fetch_all(
        f"""
        SELECT
            l.ledger_id AS entry_id,
            l.record_type AS type,
            l.seller_id,
            s.shop_name AS seller_name,
            l.order_id,
            l.notes AS reason,
            l.amount,
            l.strike_delta,
            COALESCE(s.seller_status, 'RECORDED') AS status,
            l.created_at
        FROM sla_penalties_and_vouchers l
        LEFT JOIN sellers s ON s.seller_id = l.seller_id
        WHERE {where_clause}
        ORDER BY l.ledger_id DESC
        FETCH FIRST :lim ROWS ONLY
        """,
        params,
    )
    for row in rows:
        if row.get('entry_id') is not None:
            row['entry_id'] = int(row['entry_id'])
        if row.get('seller_id') is not None:
            row['seller_id'] = int(row['seller_id'])
        if row.get('order_id') is not None:
            row['order_id'] = int(row['order_id'])
        if row.get('strike_delta') is not None:
            row['strike_delta'] = int(row['strike_delta'])
    return rows


def get_etl_rejections(limit: int = 200) -> list[dict[str, Any]]:
    """Return quarantined staging ETL rows for ADMIN / OFFICER."""
    safe_lim = _safe_limit(limit)
    rows = oracle_service.fetch_all(
        """
        SELECT
            reject_id AS rejection_id,
            'STG_OLIST_ORDERS' AS source_table,
            raw_order_id AS row_ref,
            reject_reason AS reason,
            raw_payload_summary AS raw_data,
            rejected_at AS created_at
        FROM etl_rejected_records
        ORDER BY reject_id DESC
        FETCH FIRST :lim ROWS ONLY
        """,
        {'lim': safe_lim},
    )
    for row in rows:
        if row.get('rejection_id') is not None:
            row['rejection_id'] = int(row['rejection_id'])
    return rows


def get_audit_history(
    table_name: str = '',
    action: str = '',
    limit: int = 200,
) -> list[dict[str, Any]]:
    """Return system audit trail entries for ADMIN / OFFICER with optional filters."""
    safe_lim = _safe_limit(limit)
    clauses = ['1 = 1']
    params: dict[str, Any] = {'lim': safe_lim}

    clean_table = table_name.strip().upper()
    if clean_table:
        clauses.append('UPPER(h.table_name) = :tname')
        params['tname'] = clean_table

    clean_action = action.strip().upper()
    if clean_action:
        clauses.append('UPPER(h.action_type) = :act')
        params['act'] = clean_action

    rows = oracle_service.fetch_all(
        f"""
        SELECT
            h.audit_id,
            h.table_name,
            h.record_pk AS record_id,
            h.action_type AS action,
            COALESCE(u.username, TO_CHAR(h.changed_by_user_id), 'SYSTEM_TRIGGER') AS actor,
            h.changed_at AS performed_at,
            h.old_value,
            h.new_value
        FROM system_audit_history h
        LEFT JOIN app_users u ON u.user_id = h.changed_by_user_id
        WHERE {' AND '.join(clauses)}
        ORDER BY h.audit_id DESC
        FETCH FIRST :lim ROWS ONLY
        """,
        params,
    )
    for row in rows:
        if row.get('audit_id') is not None:
            row['audit_id'] = int(row['audit_id'])
    return rows


def get_products(limit: int = 200) -> list[dict[str, Any]]:
    """Return marketplace product catalog joined with categories and latest seller."""
    safe_lim = _safe_limit(limit)
    rows = oracle_service.fetch_all(
        """
        SELECT
            p.product_id,
            COALESCE(p.external_prod_key, pc.category_name || ' #' || p.product_id) AS name,
            pc.category_id,
            pc.category_name AS category,
            p.weight_g,
            p.unit_price AS price,
            p.unit_price,
            ls.seller_id,
            ls.shop_name AS seller_name,
            'ACTIVE' AS status
        FROM products p
        JOIN product_categories pc ON pc.category_id = p.category_id
        LEFT JOIN (
            SELECT
                oi.product_id,
                MAX(oi.seller_id) KEEP (DENSE_RANK LAST ORDER BY oi.order_item_id) AS seller_id,
                MAX(s.shop_name) KEEP (DENSE_RANK LAST ORDER BY oi.order_item_id) AS shop_name
            FROM order_items oi
            JOIN sellers s ON s.seller_id = oi.seller_id
            GROUP BY oi.product_id
        ) ls ON ls.product_id = p.product_id
        ORDER BY p.product_id DESC
        FETCH FIRST :lim ROWS ONLY
        """,
        {'lim': safe_lim},
    )
    for row in rows:
        if row.get('product_id') is not None:
            row['product_id'] = int(row['product_id'])
        if row.get('category_id') is not None:
            row['category_id'] = int(row['category_id'])
        if row.get('seller_id') is not None:
            row['seller_id'] = int(row['seller_id'])
    return rows


def get_users(limit: int = 200) -> list[dict[str, Any]]:
    """Return all system users and their linked entity IDs for ADMIN."""
    safe_lim = _safe_limit(limit)
    rows = oracle_service.fetch_all(
        """
        SELECT
            u.user_id,
            u.username,
            u.full_name,
            u.email,
            u.user_role,
            u.account_status,
            COALESCE(s.seller_id, c.customer_id, cp.courier_id) AS entity_id,
            u.created_at
        FROM app_users u
        LEFT JOIN sellers s ON s.user_id = u.user_id
        LEFT JOIN customers c ON c.user_id = u.user_id
        LEFT JOIN courier_partners cp ON cp.user_id = u.user_id
        ORDER BY u.user_id ASC
        FETCH FIRST :lim ROWS ONLY
        """,
        {'lim': safe_lim},
    )
    for row in rows:
        if row.get('user_id') is not None:
            row['user_id'] = int(row['user_id'])
        if row.get('entity_id') is not None:
            row['entity_id'] = int(row['entity_id'])
    return rows
