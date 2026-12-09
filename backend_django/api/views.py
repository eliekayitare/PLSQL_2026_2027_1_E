"""Core HTTP helpers and REST API view handlers."""
from __future__ import annotations

import json
from typing import Any, Callable

from django.http import HttpRequest, JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_http_methods, require_POST

from api.services import ai_chat_service, analytics_service, auth_service, oracle_service, read_service, write_service


def json_ok(data: Any = None, status: int = 200) -> JsonResponse:
    """Return a JSON response, preserving list payloads expected by frontend clients."""
    return JsonResponse(data if data is not None else {'ok': True}, safe=not isinstance(data, list), status=status)


def json_error(message: str, code: str = 'BAD_REQUEST', status: int = 400, detail: Any = None) -> JsonResponse:
    """Return a structured error JSON payload for React ErrorBanner rendering."""
    payload: dict[str, Any] = {'ok': False, 'error': message, 'code': code}
    if detail is not None:
        payload['detail'] = detail
    return JsonResponse(payload, status=status)


def parse_json_body(request: HttpRequest) -> dict[str, Any]:
    """Safely parse a JSON object request body."""
    if not request.body or not request.body.strip():
        return {}
    content_type = (request.content_type or '').lower()
    if content_type.startswith('multipart/form-data') and not request.POST:
        return {}
    try:
        parsed = json.loads(request.body.decode('utf-8'))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError('Invalid JSON request body.') from exc
    if not isinstance(parsed, dict):
        raise ValueError('Request body must be a JSON object.')
    return parsed


def _exec_read(fn: Callable[[], Any]) -> JsonResponse:
    try:
        return json_ok(fn())
    except oracle_service.OracleServiceError as exc:
        return JsonResponse(exc.to_payload(), status=exc.status)


def _exec_write(fn: Callable[[], dict[str, Any]], success_status: int = 200) -> JsonResponse:
    try:
        return json_ok(fn(), status=success_status)
    except ValueError as exc:
        return json_error(str(exc), code='VALIDATION_ERROR', status=400)
    except write_service.ValidationError as exc:
        return JsonResponse(exc.to_payload(), status=exc.status)
    except oracle_service.OracleServiceError as exc:
        return JsonResponse(exc.to_payload(), status=exc.status)


@csrf_exempt
@require_GET
def health_view(request: HttpRequest) -> JsonResponse:
    """Lightweight readiness probe for the Django API process."""
    return json_ok({'ok': True, 'service': 'delivery-delay-penalty-api', 'database': 'oracle-thin'})


@csrf_exempt
@require_POST
def auth_login_view(request: HttpRequest) -> JsonResponse:
    """Authenticate a user via Oracle PKG_AUTH.authenticate_user."""
    try:
        body = parse_json_body(request)
    except ValueError as exc:
        return json_error(str(exc), code='VALIDATION_ERROR', status=400)

    username = str(body.get('username') or '')
    password = str(body.get('password') or '')

    try:
        token, user = auth_service.login_with_oracle(username, password)
    except auth_service.AuthError as exc:
        return JsonResponse(exc.to_payload(), status=exc.status)
    except oracle_service.OracleServiceError as exc:
        return JsonResponse(exc.to_payload(), status=exc.status)

    return json_ok({'ok': True, 'token': token, 'user': user})


@csrf_exempt
@require_POST
def auth_logout_view(request: HttpRequest) -> JsonResponse:
    """Revoke the caller's current bearer token."""
    token = auth_service.extract_bearer_token(request)
    auth_service.revoke_token(token)
    return json_ok({'ok': True, 'message': 'Signed out.'})


@csrf_exempt
@require_GET
@auth_service.require_auth()
def auth_me_view(request: HttpRequest) -> JsonResponse:
    """Return the authenticated active user's profile."""
    return json_ok({'ok': True, 'user': getattr(request, 'auth_user')})


@csrf_exempt
@require_GET
@auth_service.require_auth(roles=('ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'))
def overview_view(request: HttpRequest) -> JsonResponse:
    """Return role-scoped delivery and SLA penalty KPIs."""
    return _exec_read(lambda: read_service.get_overview(getattr(request, 'auth_user')))


@csrf_exempt
@require_http_methods(['GET', 'POST'])
@auth_service.require_auth(roles=('ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'))
def orders_view(request: HttpRequest) -> JsonResponse:
    """List role-scoped orders (GET) or place a new order via PKG_CRUD_OPS (POST)."""
    user = getattr(request, 'auth_user')
    if request.method == 'GET':
        return _exec_read(
            lambda: read_service.get_orders(
                user,
                limit=read_service._safe_limit(request.GET.get('limit'), default=200),
            )
        )

    if user['user_role'] not in ('CUSTOMER', 'ADMIN'):
        return json_error(
            f"Access Denied: Role {user['user_role']} is not permitted to place orders.",
            code='FORBIDDEN',
            status=403,
        )
    return _exec_write(lambda: write_service.place_order(user, parse_json_body(request)), success_status=201)


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('CUSTOMER', 'ADMIN'))
def order_cancel_view(request: HttpRequest, order_id: int) -> JsonResponse:
    """Cancel an order via Oracle PL/SQL."""
    return _exec_write(lambda: write_service.cancel_order(getattr(request, 'auth_user'), order_id))


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('SELLER', 'ADMIN'))
def shipment_pack_view(request: HttpRequest, order_id: int) -> JsonResponse:
    """Mark an order packed/ready via Oracle PL/SQL."""
    return _exec_write(lambda: write_service.pack_shipment(getattr(request, 'auth_user'), order_id))


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('OFFICER', 'ADMIN'))
def shipment_assign_courier_view(request: HttpRequest, order_id: int) -> JsonResponse:
    """Assign a courier via PKG_SLA_OPS.assign_courier_to_order."""
    return _exec_write(
        lambda: write_service.assign_courier(getattr(request, 'auth_user'), order_id, parse_json_body(request))
    )


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('COURIER', 'ADMIN'))
def shipment_pickup_view(request: HttpRequest, order_id: int) -> JsonResponse:
    """Confirm carrier pickup via PKG_SLA_OPS.confirm_carrier_pickup."""
    return _exec_write(
        lambda: write_service.pickup_shipment(getattr(request, 'auth_user'), order_id, parse_json_body(request))
    )


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('COURIER', 'ADMIN'))
def shipment_deliver_view(request: HttpRequest, order_id: int) -> JsonResponse:
    """Record customer delivery via PKG_SLA_OPS.record_customer_delivery."""
    return _exec_write(
        lambda: write_service.deliver_shipment(getattr(request, 'auth_user'), order_id, parse_json_body(request))
    )


@csrf_exempt
@require_GET
@auth_service.require_auth(roles=('ADMIN', 'OFFICER', 'SELLER', 'CUSTOMER'))
def sla_ledger_view(request: HttpRequest) -> JsonResponse:
    """Return role-scoped SLA strikes, fines, risk alerts, and buyer vouchers."""
    return _exec_read(
        lambda: read_service.get_sla_ledger(
            getattr(request, 'auth_user'),
            limit=read_service._safe_limit(request.GET.get('limit'), default=200),
        )
    )


@csrf_exempt
@require_GET
@auth_service.require_auth(roles=('ADMIN', 'OFFICER'))
def etl_rejections_view(request: HttpRequest) -> JsonResponse:
    """Return quarantined staging ETL rows for ADMIN / OFFICER."""
    return _exec_read(
        lambda: read_service.get_etl_rejections(
            limit=read_service._safe_limit(request.GET.get('limit'), default=200),
        )
    )


@csrf_exempt
@require_GET
@auth_service.require_auth(roles=('ADMIN', 'OFFICER'))
def audit_history_view(request: HttpRequest) -> JsonResponse:
    """Return system audit trail entries for ADMIN / OFFICER."""
    table_name = request.GET.get('table_name') or request.GET.get('table') or ''
    action = request.GET.get('action') or ''
    return _exec_read(
        lambda: read_service.get_audit_history(
            table_name=table_name,
            action=action,
            limit=read_service._safe_limit(request.GET.get('limit'), default=200),
        )
    )


@csrf_exempt
@require_http_methods(['GET', 'POST'])
@auth_service.require_auth(roles=('ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'))
def products_view(request: HttpRequest) -> JsonResponse:
    """List marketplace products (GET) or create via PKG_CRUD_OPS (POST)."""
    user = getattr(request, 'auth_user')
    if request.method == 'GET':
        return _exec_read(
            lambda: read_service.get_products(
                limit=read_service._safe_limit(request.GET.get('limit'), default=200),
            )
        )

    if user['user_role'] not in ('SELLER', 'ADMIN'):
        return json_error(
            f"Access Denied: Role {user['user_role']} is not permitted to create products.",
            code='FORBIDDEN',
            status=403,
        )
    return _exec_write(lambda: write_service.create_product(user, parse_json_body(request)), success_status=201)


@csrf_exempt
@require_http_methods(['PUT', 'PATCH', 'DELETE'])
@auth_service.require_auth(roles=('SELLER', 'ADMIN'))
def product_detail_view(request: HttpRequest, product_id: int) -> JsonResponse:
    """Update product price/weight via PKG_CRUD_OPS or delete product via Oracle PL/SQL."""
    user = getattr(request, 'auth_user')
    if request.method in ('PUT', 'PATCH'):
        return _exec_write(lambda: write_service.update_product(user, product_id, parse_json_body(request)))
    return _exec_write(lambda: write_service.delete_product(user, product_id))


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('CUSTOMER', 'ADMIN'))
def reviews_view(request: HttpRequest) -> JsonResponse:
    """Submit a 1-5 order review via PKG_CRUD_OPS.submit_review."""
    return _exec_write(lambda: write_service.submit_review(getattr(request, 'auth_user'), parse_json_body(request)))


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('SELLER', 'ADMIN'))
def seller_withdraw_view(request: HttpRequest, seller_id: int) -> JsonResponse:
    """Withdraw seller payout via PKG_SLA_OPS.withdraw_seller_payout."""
    return _exec_write(
        lambda: write_service.withdraw_seller_payout(getattr(request, 'auth_user'), seller_id, parse_json_body(request))
    )


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('ADMIN',))
def seller_reinstate_view(request: HttpRequest, seller_id: int) -> JsonResponse:
    """Reinstate a suspended seller via PKG_SLA_OPS.reinstate_seller."""
    return _exec_write(lambda: write_service.reinstate_seller(getattr(request, 'auth_user'), seller_id))


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('OFFICER', 'ADMIN'))
def etl_run_view(request: HttpRequest) -> JsonResponse:
    """Trigger Oracle PKG_ETL_OLIST.run_etl_cleaning."""
    return _exec_write(lambda: write_service.run_etl_cleaning(getattr(request, 'auth_user'), parse_json_body(request)))


@csrf_exempt
@require_http_methods(['GET', 'POST'])
@auth_service.require_auth(roles=('ADMIN',))
def users_view(request: HttpRequest) -> JsonResponse:
    """List system users (GET) or create a new user (POST) for ADMIN."""
    if request.method == 'GET':
        return _exec_read(
            lambda: read_service.get_users(
                limit=read_service._safe_limit(request.GET.get('limit'), default=200),
            )
        )
    return _exec_write(
        lambda: write_service.create_user(getattr(request, 'auth_user'), parse_json_body(request)),
        success_status=201,
    )


@csrf_exempt
@require_http_methods(['PATCH'])
@auth_service.require_auth(roles=('ADMIN',))
def user_status_view(request: HttpRequest, user_id: int) -> JsonResponse:
    """Update a user's account_status via PKG_CRUD_OPS.set_user_status."""
    return _exec_write(
        lambda: write_service.set_user_status(getattr(request, 'auth_user'), user_id, parse_json_body(request))
    )


@csrf_exempt
@require_GET
@auth_service.require_auth(roles=('ADMIN', 'OFFICER', 'SELLER'))
def analytics_view(request: HttpRequest) -> JsonResponse:
    """Compute delivery analytics and ML transit-day predictions."""
    return _exec_read(lambda: analytics_service.get_analytics(getattr(request, 'auth_user')))


@csrf_exempt
@require_POST
@auth_service.require_auth(roles=('ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'))
def chat_view(request: HttpRequest) -> JsonResponse:
    """Answer database-only natural-language questions over V_* views."""
    try:
        body = parse_json_body(request)
    except ValueError as exc:
        return json_error(str(exc), code='VALIDATION_ERROR', status=400)

    prompt = str(body.get('prompt') or body.get('question') or '')
    return _exec_read(lambda: ai_chat_service.answer_question(getattr(request, 'auth_user'), prompt))
