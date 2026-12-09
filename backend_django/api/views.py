"""Core HTTP helpers and health endpoint for the Delivery Delay & Seller Penalty API."""
from __future__ import annotations

import json
from typing import Any

from django.http import HttpRequest, JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET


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
    if not request.body:
        return {}
    try:
        parsed = json.loads(request.body.decode('utf-8'))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError('Invalid JSON request body.') from exc
    if not isinstance(parsed, dict):
        raise ValueError('Request body must be a JSON object.')
    return parsed


@csrf_exempt
@require_GET
def health_view(request: HttpRequest) -> JsonResponse:
    """Lightweight readiness probe for the Django API process."""
    return json_ok({'ok': True, 'service': 'delivery-delay-penalty-api', 'database': 'oracle-thin'})
