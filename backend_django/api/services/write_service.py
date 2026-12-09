"""PL/SQL write and SLA action orchestration backed by Oracle packages."""
from __future__ import annotations

import datetime
from typing import Any

import oracledb

from api.services import auth_service, oracle_service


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


def _resolve_category_id(body: dict[str, Any]) -> int:
    if body.get('category_id') is not None and str(body.get('category_id')).strip() != '':
        return _to_int(body.get('category_id'), 'category_id')

    cat_name = str(body.get('category') or 'general').strip() or 'general'
    row = oracle_service.fetch_one(
        'SELECT category_id FROM product_categories WHERE LOWER(category_name) = LOWER(:cname)',
        {'cname': cat_name},
    )
    if row and row.get('category_id') is not None:
        return int(row['category_id'])

    out = oracle_service.execute_plsql(
        """
        BEGIN
            INSERT INTO product_categories (category_name)
            VALUES (:cname)
            RETURNING category_id INTO :o_cat_id;
        END;
        """,
        bind_params={'cname': cat_name},
        out_types={'o_cat_id': oracledb.NUMBER},
        commit=True,
    )
    return int(out['o_cat_id'])


def create_product(user: dict[str, Any], body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_CRUD_OPS.create_product (enforces role, suspension, and positive price/weight)."""
    actor_user_id = int(user['user_id'])
    if user['user_role'] == 'SELLER':
        seller_id = user.get('entity_id')
        if seller_id is None:
            raise ValidationError('Seller profile is not linked to this user.')
        seller_id = int(seller_id)
    else:
        raw_sid = body.get('seller_id')
        if raw_sid is not None and str(raw_sid).strip() != '':
            seller_id = _to_int(raw_sid, 'seller_id')
        else:
            row = oracle_service.fetch_one('SELECT seller_id FROM sellers ORDER BY seller_id ASC FETCH FIRST 1 ROWS ONLY')
            if not row:
                raise ValidationError('seller_id is required.')
            seller_id = int(row['seller_id'])

    raw_price = body.get('unit_price') if body.get('unit_price') is not None else body.get('price')
    if raw_price is None or raw_price == '':
        raise ValidationError('unit_price (or price) is required.')
    try:
        unit_price = float(raw_price)
    except (TypeError, ValueError) as exc:
        raise ValidationError('unit_price must be a valid number.') from exc

    raw_weight = body.get('weight_g')
    try:
        weight_g = float(raw_weight) if raw_weight is not None and raw_weight != '' else 500.0
    except (TypeError, ValueError) as exc:
        raise ValidationError('weight_g must be a valid number.') from exc

    category_id = _resolve_category_id(body)
    out = oracle_service.call_proc(
        'pkg_crud_ops.create_product',
        in_params={
            'p_actor_user_id': actor_user_id,
            'p_seller_id': seller_id,
            'p_category_id': category_id,
            'p_weight_g': weight_g,
            'p_unit_price': unit_price,
        },
        out_types={'o_product_id': oracledb.NUMBER},
        commit=True,
    )
    return {
        'ok': True,
        'product_id': int(out['o_product_id']),
        'message': 'Product created.',
    }


def update_product(user: dict[str, Any], product_id: int, body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_CRUD_OPS.update_product_price_weight."""
    actor_user_id = int(user['user_id'])
    raw_price = body.get('unit_price') if body.get('unit_price') is not None else body.get('price')
    raw_weight = body.get('weight_g')

    if raw_price is None or raw_price == '' or raw_weight is None or raw_weight == '':
        existing = oracle_service.fetch_one(
            'SELECT weight_g, unit_price FROM products WHERE product_id = :pid',
            {'pid': int(product_id)},
        )
        if existing is None:
            raise ValidationError(f'Product not found: {product_id}', code='NOT_FOUND', status=404)
        if raw_price is None or raw_price == '':
            raw_price = existing['unit_price']
        if raw_weight is None or raw_weight == '':
            raw_weight = existing['weight_g']

    try:
        unit_price = float(raw_price)
        weight_g = float(raw_weight)
    except (TypeError, ValueError) as exc:
        raise ValidationError('unit_price and weight_g must be valid numbers.') from exc

    oracle_service.call_proc(
        'pkg_crud_ops.update_product_price_weight',
        in_params={
            'p_actor_user_id': actor_user_id,
            'p_product_id': int(product_id),
            'p_weight_g': weight_g,
            'p_unit_price': unit_price,
        },
        commit=True,
    )
    return {'ok': True, 'product_id': int(product_id), 'message': 'Product updated.'}


def delete_product(user: dict[str, Any], product_id: int) -> dict[str, Any]:
    """Delete a product via Oracle PL/SQL enforcing role and FK constraints."""
    actor_user_id = int(user['user_id'])
    plsql = """
    BEGIN
        pkg_auth.assert_role(:p_actor_user_id, 'SELLER');
        DELETE FROM products WHERE product_id = :p_product_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Product not found: ' || :p_product_id);
        END IF;
    END;
    """
    oracle_service.execute_plsql(
        plsql,
        bind_params={'p_actor_user_id': actor_user_id, 'p_product_id': int(product_id)},
        commit=True,
    )
    return {'ok': True, 'product_id': int(product_id), 'message': 'Product deleted.'}


def submit_review(user: dict[str, Any], body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_CRUD_OPS.submit_review (surfaces ORA-20005 if order is not delivered)."""
    actor_user_id = int(user['user_id'])
    raw_score = body.get('review_score') if body.get('review_score') is not None else body.get('rating')
    score = _to_int(raw_score, 'review_score')
    comment = str(body.get('comment') if body.get('comment') is not None else body.get('review_comment') or '').strip()

    raw_order_id = body.get('order_id')
    if raw_order_id is not None and str(raw_order_id).strip() != '':
        order_id = _to_int(raw_order_id, 'order_id')
    elif body.get('product_id') is not None and str(body.get('product_id')).strip() != '':
        product_id = _to_int(body.get('product_id'), 'product_id')
        cust_id = user.get('entity_id')
        row = oracle_service.fetch_one(
            """
            SELECT o.order_id
            FROM orders o
            JOIN order_items oi ON oi.order_id = o.order_id
            WHERE oi.product_id = :pid
              AND (:cid IS NULL OR o.customer_id = :cid)
            ORDER BY CASE WHEN o.order_status IN ('DELIVERED', 'DELAYED') THEN 0 ELSE 1 END,
                     o.order_id DESC
            FETCH FIRST 1 ROWS ONLY
            """,
            {'pid': product_id, 'cid': int(cust_id) if cust_id is not None else None},
        )
        if not row or row.get('order_id') is None:
            raise ValidationError('No order found for this product to review.')
        order_id = int(row['order_id'])
    else:
        raise ValidationError('order_id (or product_id) is required.')

    oracle_service.call_proc(
        'pkg_crud_ops.submit_review',
        in_params={
            'p_actor_user_id': actor_user_id,
            'p_order_id': order_id,
            'p_review_score': score,
            'p_comment': comment,
        },
        commit=True,
    )
    return {'ok': True, 'order_id': order_id, 'review_score': score, 'message': 'Review submitted.'}


def withdraw_seller_payout(user: dict[str, Any], seller_id: int, body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_SLA_OPS.withdraw_seller_payout (surfaces ORA-20004 if suspended or invalid)."""
    actor_user_id = int(user['user_id'])
    if user['user_role'] == 'SELLER' and user.get('entity_id') is not None and int(user['entity_id']) != int(seller_id):
        raise ValidationError(
            'Access Denied: Sellers can only withdraw from their own payout balance.',
            code='FORBIDDEN',
            status=403,
        )

    raw_amount = body.get('amount')
    if raw_amount is not None and raw_amount != '':
        try:
            amount = float(raw_amount)
        except (TypeError, ValueError) as exc:
            raise ValidationError('amount must be a valid number.') from exc
    else:
        row = oracle_service.fetch_one(
            'SELECT payout_balance FROM sellers WHERE seller_id = :sid',
            {'sid': int(seller_id)},
        )
        if row is None:
            raise ValidationError(f'Seller not found: {seller_id}', code='NOT_FOUND', status=404)
        amount = float(row.get('payout_balance') or 0)

    oracle_service.call_proc(
        'pkg_sla_ops.withdraw_seller_payout',
        in_params={
            'p_actor_user_id': actor_user_id,
            'p_seller_id': int(seller_id),
            'p_amount': amount,
        },
        commit=True,
    )
    return {
        'ok': True,
        'seller_id': int(seller_id),
        'amount': amount,
        'message': f'Payout withdrawal of {amount:.2f} processed for seller #{seller_id}.',
    }


def reinstate_seller(user: dict[str, Any], seller_id: int) -> dict[str, Any]:
    """Call PKG_SLA_OPS.reinstate_seller to restore ACTIVE status and reset strikes."""
    actor_user_id = int(user['user_id'])
    oracle_service.call_proc(
        'pkg_sla_ops.reinstate_seller',
        in_params={'p_actor_user_id': actor_user_id, 'p_seller_id': int(seller_id)},
        commit=True,
    )
    return {'ok': True, 'seller_id': int(seller_id), 'message': f'Seller #{seller_id} reinstated.'}


def run_etl_cleaning(user: dict[str, Any], body: dict[str, Any]) -> dict[str, Any]:
    """Run PKG_ETL_OLIST.run_etl_cleaning after PKG_AUTH.assert_role('OFFICER')."""
    actor_user_id = int(user['user_id'])
    raw_limit = body.get('batch_limit', 500)
    batch_limit = _to_int(raw_limit if raw_limit not in (None, '') else 500, 'batch_limit')

    plsql = """
    BEGIN
        pkg_auth.assert_role(:p_actor_user_id, 'OFFICER');
        pkg_etl_olist.run_etl_cleaning(:p_actor_user_id, :p_batch_limit);
    END;
    """
    oracle_service.execute_plsql(
        plsql,
        bind_params={'p_actor_user_id': actor_user_id, 'p_batch_limit': batch_limit},
        commit=True,
    )
    return {'ok': True, 'batch_limit': batch_limit, 'message': 'Staging ETL cleaning completed.'}


def create_user(user: dict[str, Any], body: dict[str, Any]) -> dict[str, Any]:
    """Create a new APP_USERS account (and role profile) via Oracle PL/SQL."""
    actor_user_id = int(user['user_id'])
    username = str(body.get('username') or '').strip()
    full_name = str(body.get('full_name') or '').strip()
    password = str(body.get('password') or '')
    user_role = str(body.get('user_role') or 'CUSTOMER').strip().upper()
    email = str(body.get('email') or f'{username}@sla-market.local').strip()

    if not username or not full_name or not password:
        raise ValidationError('username, full_name, and password are required.')
    if user_role not in ('ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'):
        raise ValidationError(f'Invalid user_role: {user_role}')

    pw_hash = auth_service.hash_password_sha256(password)
    city = str(body.get('city') or 'Kigali').strip()
    state_code = str(body.get('state_code') or 'RW').strip()[:10]
    shop_name = str(body.get('shop_name') or f'{full_name} Shop').strip()
    vehicle_type = str(body.get('vehicle_type') or 'VAN').strip().upper()
    max_weight_g = float(body.get('max_weight_g') or (20000 if vehicle_type == 'MOTORBIKE' else 250000))

    plsql = """
    DECLARE
        v_uid NUMBER;
    BEGIN
        pkg_auth.assert_role(:p_actor_user_id, 'ADMIN');

        INSERT INTO app_users (username, password_hash, full_name, email, user_role, account_status)
        VALUES (:p_username, :p_password_hash, :p_full_name, :p_email, :p_user_role, 'ACTIVE')
        RETURNING user_id INTO v_uid;

        IF :p_user_role = 'SELLER' THEN
            INSERT INTO sellers (user_id, shop_name, city, state_code, payout_balance)
            VALUES (v_uid, :p_shop_name, :p_city, :p_state_code, 0);
        ELSIF :p_user_role = 'CUSTOMER' THEN
            INSERT INTO customers (user_id, city, state_code)
            VALUES (v_uid, :p_city, :p_state_code);
        ELSIF :p_user_role = 'COURIER' THEN
            INSERT INTO courier_partners (user_id, company_name, vehicle_type, max_weight_g)
            VALUES (v_uid, :p_full_name, :p_vehicle_type, :p_max_weight_g);
        END IF;

        :o_user_id := v_uid;
    END;
    """
    out = oracle_service.execute_plsql(
        plsql,
        bind_params={
            'p_actor_user_id': actor_user_id,
            'p_username': username,
            'p_password_hash': pw_hash,
            'p_full_name': full_name,
            'p_email': email,
            'p_user_role': user_role,
            'p_shop_name': shop_name,
            'p_city': city,
            'p_state_code': state_code,
            'p_vehicle_type': vehicle_type,
            'p_max_weight_g': max_weight_g,
        },
        out_types={'o_user_id': oracledb.NUMBER},
        commit=True,
    )
    return {
        'ok': True,
        'user_id': int(out['o_user_id']),
        'username': username,
        'user_role': user_role,
        'message': f'User {full_name} created.',
    }


def set_user_status(user: dict[str, Any], target_user_id: int, body: dict[str, Any]) -> dict[str, Any]:
    """Call PKG_CRUD_OPS.set_user_status to toggle ACTIVE / INACTIVE / SUSPENDED."""
    actor_user_id = int(user['user_id'])
    new_status = str(body.get('account_status') or body.get('status') or '').strip().upper()
    if not new_status:
        raise ValidationError('account_status is required.')

    oracle_service.call_proc(
        'pkg_crud_ops.set_user_status',
        in_params={
            'p_actor_user_id': actor_user_id,
            'p_target_uid': int(target_user_id),
            'p_new_status': new_status,
        },
        commit=True,
    )
    return {
        'ok': True,
        'user_id': int(target_user_id),
        'account_status': new_status,
        'message': f'User #{target_user_id} set to {new_status}.',
    }
