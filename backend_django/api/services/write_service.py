"""PL/SQL write and SLA action orchestration backed by Oracle packages."""
from __future__ import annotations

import datetime
from typing import Any

import oracledb

from api.services import oracle_service


class ValidationError(Exception):
    """Lightweight request payload validation error."""

    def __init__(self, message: str, code: str = 'VALIDATION_ERROR', status: int = 400) -> None:
        super().__init__(message)
        self.message = message
        self.code = code
        self.status = status

    def to_payload(self) -> dict[str, Any]:
        return {'ok': False, 'error': self.message, 'code': self.code}


def _to_int(value: Any, field_name: str) -> int:
    if value is None or value == '':
        raise ValidationError(f'{field_name} is required.')
    try:
        return int(value)
    except (TypeError, ValueError) as exc:
        raise ValidationError(f'{field_name} must be a valid integer.') from exc


def _parse_optional_timestamp(raw: Any, field_name: str) -> datetime.datetime | None:
    if raw is None or raw == '':
        return None
    if isinstance(raw, datetime.datetime):
        return raw
    try:
        return datetime.datetime.fromisoformat(str(raw).replace('Z', '+00:00')).replace(tzinfo=None)
    except ValueError as exc:
        raise ValidationError(f'{field_name} must be an ISO-8601 timestamp.') from exc


def _resolve_seller_for_product(product_id: int, explicit_seller_id: Any = None) -> int:
    if explicit_seller_id is not None and explicit_seller_id != '':
        return _to_int(explicit_seller_id, 'seller_id')

    row = oracle_service.fetch_one(
        """
        SELECT seller_id
        FROM order_items
        WHERE product_id = :pid
        ORDER BY order_item_id DESC
        FETCH FIRST 1 ROWS ONLY
        """,
        {'pid': product_id},
    )
    if row and row.get('seller_id') is not None:
        return int(row['seller_id'])

    fallback = oracle_service.fetch_one(
        """
        SELECT seller_id
        FROM sellers
        ORDER BY CASE WHEN seller_status = 'ACTIVE' THEN 0 ELSE 1 END, seller_id ASC
        FETCH FIRST 1 ROWS ONLY
        """
    )
    if fallback and fallback.get('seller_id') is not None:
        return int(fallback['seller_id'])

    raise ValidationError('seller_id could not be resolved for this product.')


def place_order(user: dict[str, Any], body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_CRUD_OPS.place_order passing authenticated actor user_id."""
    actor_user_id = int(user['user_id'])
    product_id = _to_int(body.get('product_id'), 'product_id')

    if user['user_role'] == 'CUSTOMER':
        customer_id = user.get('entity_id')
        if customer_id is None:
            raise ValidationError('Customer profile is not linked to this user.')
        customer_id = int(customer_id)
    else:
        customer_id = _to_int(body.get('customer_id') or user.get('entity_id'), 'customer_id')

    seller_id = _resolve_seller_for_product(product_id, body.get('seller_id'))
    promised_days = int(body.get('promised_days') or 5)

    out = oracle_service.call_proc(
        'pkg_crud_ops.place_order',
        in_params={
            'p_actor_user_id': actor_user_id,
            'p_customer_id': customer_id,
            'p_product_id': product_id,
            'p_seller_id': seller_id,
            'p_promised_days': promised_days,
        },
        out_types={'o_order_id': oracledb.NUMBER},
        commit=True,
    )
    return {
        'ok': True,
        'order_id': int(out['o_order_id']),
        'message': f"Order #{int(out['o_order_id'])} placed.",
    }


def cancel_order(user: dict[str, Any], order_id: int) -> dict[str, Any]:
    """Cancel an order via Oracle PL/SQL enforcing role, ownership, and status checks."""
    actor_user_id = int(user['user_id'])
    scoped_customer_id = int(user['entity_id']) if user['user_role'] == 'CUSTOMER' and user.get('entity_id') is not None else None

    plsql = """
    DECLARE
        v_cust_id NUMBER;
        v_status  orders.order_status%TYPE;
    BEGIN
        pkg_auth.assert_role(:p_actor_user_id, 'CUSTOMER');

        SELECT customer_id, order_status
        INTO v_cust_id, v_status
        FROM orders
        WHERE order_id = :p_order_id;

        IF :p_scoped_cust_id IS NOT NULL AND v_cust_id <> :p_scoped_cust_id THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: You can only cancel your own orders.');
        END IF;

        IF v_status IN ('DELIVERED', 'DELAYED', 'CANCELLED', 'IN_TRANSIT') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Order #' || :p_order_id || ' cannot be cancelled from status ' || v_status || '.');
        END IF;

        UPDATE orders SET order_status = 'CANCELLED' WHERE order_id = :p_order_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20005, 'Order not found: ' || :p_order_id);
    END;
    """
    oracle_service.execute_plsql(
        plsql,
        bind_params={
            'p_actor_user_id': actor_user_id,
            'p_order_id': int(order_id),
            'p_scoped_cust_id': scoped_customer_id,
        },
        commit=True,
    )
    return {'ok': True, 'order_id': int(order_id), 'message': f'Order #{order_id} cancelled.'}


def pack_shipment(user: dict[str, Any], order_id: int) -> dict[str, Any]:
    """Mark an order as PACKED via Oracle PL/SQL enforcing seller role and ownership."""
    actor_user_id = int(user['user_id'])
    scoped_seller_id = int(user['entity_id']) if user['user_role'] == 'SELLER' and user.get('entity_id') is not None else None

    plsql = """
    DECLARE
        v_status    orders.order_status%TYPE;
        v_match_cnt NUMBER;
        v_s_status  sellers.seller_status%TYPE;
    BEGIN
        pkg_auth.assert_role(:p_actor_user_id, 'SELLER');

        SELECT order_status INTO v_status FROM orders WHERE order_id = :p_order_id;

        IF :p_scoped_seller_id IS NOT NULL THEN
            SELECT COUNT(*) INTO v_match_cnt
            FROM order_items
            WHERE order_id = :p_order_id AND seller_id = :p_scoped_seller_id;

            IF v_match_cnt = 0 THEN
                RAISE_APPLICATION_ERROR(-20001, 'Access Denied: Order does not belong to this seller.');
            END IF;

            SELECT seller_status INTO v_s_status FROM sellers WHERE seller_id = :p_scoped_seller_id;
            IF v_s_status = 'SUSPENDED' THEN
                RAISE_APPLICATION_ERROR(-20002, 'Rule Violation: Suspended sellers cannot pack orders.');
            END IF;
        END IF;

        IF v_status NOT IN ('CREATED', 'PAID') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Order #' || :p_order_id || ' cannot be packed from status ' || v_status || '.');
        END IF;

        UPDATE orders SET order_status = 'PACKED' WHERE order_id = :p_order_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20005, 'Order not found: ' || :p_order_id);
    END;
    """
    oracle_service.execute_plsql(
        plsql,
        bind_params={
            'p_actor_user_id': actor_user_id,
            'p_order_id': int(order_id),
            'p_scoped_seller_id': scoped_seller_id,
        },
        commit=True,
    )
    return {'ok': True, 'order_id': int(order_id), 'message': f'Order #{order_id} marked packed/ready.'}


def assign_courier(user: dict[str, Any], order_id: int, body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_SLA_OPS.assign_courier_to_order (surfaces ORA-20003 on weight violations)."""
    actor_user_id = int(user['user_id'])
    raw_courier = body.get('courier_id')
    if raw_courier is not None and str(raw_courier).strip() != '':
        courier_id = _to_int(raw_courier, 'courier_id')
    else:
        vehicle_type = str(body.get('vehicle_type') or '').strip().upper()
        if not vehicle_type:
            raise ValidationError('courier_id is required.')
        row = oracle_service.fetch_one(
            """
            SELECT courier_id
            FROM courier_partners
            WHERE UPPER(vehicle_type) = :vt AND courier_status = 'ACTIVE'
            ORDER BY courier_id ASC
            FETCH FIRST 1 ROWS ONLY
            """,
            {'vt': vehicle_type},
        )
        if not row or row.get('courier_id') is None:
            raise ValidationError(f'No active courier found for vehicle type {vehicle_type}.')
        courier_id = int(row['courier_id'])

    oracle_service.call_proc(
        'pkg_sla_ops.assign_courier_to_order',
        in_params={
            'p_actor_user_id': actor_user_id,
            'p_order_id': int(order_id),
            'p_courier_id': courier_id,
        },
        commit=True,
    )
    return {
        'ok': True,
        'order_id': int(order_id),
        'courier_id': courier_id,
        'message': f'Courier #{courier_id} assigned to order #{order_id}.',
    }


def pickup_shipment(user: dict[str, Any], order_id: int, body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_SLA_OPS.confirm_carrier_pickup (triggers 48h handover SLA & 5-strike suspension)."""
    actor_user_id = int(user['user_id'])
    pickup_ts = _parse_optional_timestamp(body.get('pickup_at') or body.get('carrier_handover_at'), 'pickup_at')
    in_params: dict[str, Any] = {
        'p_actor_user_id': actor_user_id,
        'p_order_id': int(order_id),
    }
    if pickup_ts is not None:
        in_params['p_pickup_ts'] = pickup_ts

    oracle_service.call_proc('pkg_sla_ops.confirm_carrier_pickup', in_params=in_params, commit=True)
    return {'ok': True, 'order_id': int(order_id), 'message': f'Pickup confirmed for order #{order_id}.'}


def deliver_shipment(user: dict[str, Any], order_id: int, body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_SLA_OPS.record_customer_delivery (triggers >3-day buyer delay voucher)."""
    actor_user_id = int(user['user_id'])
    delivery_ts = _parse_optional_timestamp(body.get('delivered_at') or body.get('actual_delivery_at'), 'delivered_at')
    in_params: dict[str, Any] = {
        'p_actor_user_id': actor_user_id,
        'p_order_id': int(order_id),
    }
    if delivery_ts is not None:
        in_params['p_delivery_ts'] = delivery_ts

    oracle_service.call_proc('pkg_sla_ops.record_customer_delivery', in_params=in_params, commit=True)
    return {'ok': True, 'order_id': int(order_id), 'message': f'Delivery recorded for order #{order_id}.'}
