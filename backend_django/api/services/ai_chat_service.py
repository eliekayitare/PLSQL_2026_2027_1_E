"""Strict database-only AI chat service ('Ask Your System') over allowlisted V_* views."""
from __future__ import annotations

import json
import re
from typing import Any

import requests
from django.conf import settings

from api.services import oracle_service

NOT_AVAILABLE_MSG = 'This information is not available in our database.'

ALLOWED_VIEWS: dict[str, dict[str, Any]] = {
    'V_SELLER_SLA_SUMMARY': {
        'columns': [
            'seller_id', 'shop_name', 'seller_city', 'seller_state', 'seller_status',
            'monthly_strikes', 'payout_balance', 'total_orders', 'late_handovers', 'total_fines',
        ],
        'roles': {'ADMIN', 'OFFICER', 'SELLER'},
        'scope_col': {'SELLER': 'seller_id'},
    },
    'V_DELIVERY_DELAY_STATS': {
        'columns': [
            'category_name', 'buyer_state', 'seller_state', 'total_orders',
            'avg_delivery_days', 'late_orders', 'avg_review_score',
        ],
        'roles': {'ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'},
        'scope_col': {},
    },
    'V_MONTHLY_FULFILLMENT_TRENDS': {
        'columns': [
            'order_month', 'order_day_name', 'order_count', 'avg_handover_hours', 'avg_transit_days',
        ],
        'roles': {'ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'},
        'scope_col': {},
    },
    'V_ORDER_TRACKING_SUMMARY': {
        'columns': [
            'order_id', 'customer_id', 'seller_id', 'courier_id', 'order_status',
            'purchase_timestamp', 'promised_delivery_date', 'carrier_handover_at',
            'actual_delivery_at', 'predicted_transit_days', 'delay_risk_flag',
            'seller_late_flag', 'buyer_late_flag', 'order_total',
        ],
        'roles': {'ADMIN', 'OFFICER', 'SELLER', 'COURIER', 'CUSTOMER'},
        'scope_col': {'SELLER': 'seller_id', 'CUSTOMER': 'customer_id', 'COURIER': 'courier_id'},
    },
    'V_ETL_REJECT_SUMMARY': {
        'columns': ['reject_reason', 'rejected_count', 'last_rejected_at'],
        'roles': {'ADMIN', 'OFFICER'},
        'scope_col': {},
    },
}

_FORBIDDEN_SQL_RE = re.compile(
    r'\b(INSERT|UPDATE|DELETE|DROP|ALTER|TRUNCATE|MERGE|CREATE|EXEC|EXECUTE|BEGIN|DECLARE|GRANT|REVOKE|CALL|COMMIT|ROLLBACK|INTO|UNION)\b',
    re.IGNORECASE,
)
_TABLE_REF_RE = re.compile(r'\b(?:FROM|JOIN)\s+([A-Za-z_][A-Za-z0-9_.$]*)', re.IGNORECASE)


class SqlFirewallError(Exception):
    """Raised when generated SQL violates read-only view firewall rules."""


def validate_readonly_sql(sql: str) -> tuple[str, list[str]]:
    """Enforce single-statement SELECT over allowlisted V_* views only."""
    cleaned = (sql or '').strip()
    if not cleaned:
        raise SqlFirewallError('Empty SQL query.')

    if ';' in cleaned:
        raise SqlFirewallError('Semicolons are forbidden.')

    if '--' in cleaned or '/*' in cleaned or '*/' in cleaned:
        raise SqlFirewallError('SQL comments are forbidden.')

    if not re.match(r'^SELECT\b', cleaned, re.IGNORECASE):
        raise SqlFirewallError('Only SELECT statements are permitted.')

    if _FORBIDDEN_SQL_RE.search(cleaned):
        raise SqlFirewallError('Forbidden SQL keyword detected.')

    refs = _TABLE_REF_RE.findall(cleaned)
    if not refs:
        raise SqlFirewallError('SELECT statement must reference an allowed V_* view.')

    views_used: list[str] = []
    for ref in refs:
        upper_ref = ref.upper()
        if '.' in upper_ref or not upper_ref.startswith('V_') or upper_ref not in ALLOWED_VIEWS:
            raise SqlFirewallError(f'Table or view not in V_* allowlist: {ref}')
        if upper_ref not in views_used:
            views_used.append(upper_ref)

    if not re.search(r'\bFETCH\s+FIRST\b|\bROWNUM\b', cleaned, re.IGNORECASE):
        cleaned = f'{cleaned} FETCH FIRST 50 ROWS ONLY'

    return cleaned, views_used


def apply_role_scope(sql: str, views_used: list[str], user: dict[str, Any]) -> tuple[str, dict[str, Any]]:
    """Verify view role access and wrap row-scoped views with bound entity filters."""
    role = str(user.get('user_role') or '').upper()
    entity_id = user.get('entity_id')
    params: dict[str, Any] = {}
    scoped_sql = sql

    for view_name in views_used:
        meta = ALLOWED_VIEWS[view_name]
        if role not in meta['roles']:
            raise SqlFirewallError(f'Role {role} is not permitted to query {view_name}.')

        scope_col = meta['scope_col'].get(role)
        if scope_col:
            if entity_id is None:
                raise SqlFirewallError(f'Role {role} has no linked entity_id for {view_name}.')
            params['scope_eid'] = int(entity_id)
            pattern = re.compile(rf'(?<!\w){view_name}(?!\w)', re.IGNORECASE)
            scoped_sql = pattern.sub(
                f'(SELECT * FROM {view_name.lower()} WHERE {scope_col} = :scope_eid)',
                scoped_sql,
            )

    return scoped_sql, params


def _build_schema_prompt() -> str:
    lines = [
        'You translate user questions into a single Oracle SQL SELECT statement.',
        'STRICT RULES:',
        '1. Use ONLY the V_* views listed below. Never query base tables.',
        '2. Return ONLY JSON: {"sql": "SELECT ..."} or {"out_of_scope": true}.',
        '3. Single SELECT only. No semicolons, comments, DML, DDL, or PL/SQL.',
        '4. If the question cannot be answered from these views, return {"out_of_scope": true}.',
        'ALLOWED VIEWS:',
    ]
    for vname, meta in ALLOWED_VIEWS.items():
        lines.append(f"- {vname}({', '.join(meta['columns'])})")
    return '\n'.join(lines)


def _try_llm_nl_to_sql(prompt: str) -> str | None:
    """Optionally call local Ollama or OpenAI-compatible endpoint configured in .env."""
    cfg = getattr(settings, 'AI_LLM_CONFIG', {})
    base_url = (cfg.get('base_url') or '').rstrip('/')
    if not base_url:
        return None

    system_msg = _build_schema_prompt()
    headers = {'Content-Type': 'application/json'}
    api_key = cfg.get('api_key') or ''
    if api_key:
        headers['Authorization'] = f'Bearer {api_key}'

    try:
        if base_url.endswith('/api/chat') or ':11434' in base_url and '/v1' not in base_url:
            url = base_url if base_url.endswith('/api/chat') else f'{base_url}/api/chat'
            resp = requests.post(
                url,
                headers=headers,
                json={
                    'model': cfg.get('model') or 'qwen2.5-coder:7b',
                    'stream': False,
                    'messages': [
                        {'role': 'system', 'content': system_msg},
                        {'role': 'user', 'content': prompt},
                    ],
                },
                timeout=int(cfg.get('timeout_seconds') or 15),
            )
            resp.raise_for_status()
            content = (resp.json().get('message') or {}).get('content') or ''
        else:
            url = base_url if base_url.endswith('/chat/completions') else f'{base_url}/chat/completions'
            resp = requests.post(
                url,
                headers=headers,
                json={
                    'model': cfg.get('model') or 'gpt-4o-mini',
                    'temperature': 0,
                    'messages': [
                        {'role': 'system', 'content': system_msg},
                        {'role': 'user', 'content': prompt},
                    ],
                },
                timeout=int(cfg.get('timeout_seconds') or 15),
            )
            resp.raise_for_status()
            choices = resp.json().get('choices') or []
            content = ((choices[0].get('message') or {}).get('content') or '') if choices else ''
    except Exception:
        return None

    match = re.search(r'\{.*\}', content, re.DOTALL)
    if not match:
        return None
    try:
        parsed = json.loads(match.group(0))
    except json.JSONDecodeError:
        return None
    if parsed.get('out_of_scope'):
        return None
    sql = parsed.get('sql')
    return str(sql).strip() if sql else None


def plan_deterministic_sql(prompt: str) -> str | None:
    """Schema-locked deterministic NL -> SELECT planner over V_* views."""
    q = (prompt or '').strip().lower()
    if not q:
        return None

    # Reject obvious SQL injection attempts or non-domain general trivia immediately.
    if _FORBIDDEN_SQL_RE.search(q) and 'strike' not in q and 'order' not in q:
        return None

    if any(k in q for k in ('etl', 'reject', 'quarantine', 'bad row', 'cleaning')):
        return (
            'SELECT reject_reason, rejected_count, last_rejected_at '
            'FROM V_ETL_REJECT_SUMMARY '
            'ORDER BY rejected_count DESC'
        )

    if any(k in q for k in ('seller', 'shop', 'strike', 'suspended', 'probation', 'fine', 'payout', 'handover')):
        if 'suspend' in q:
            return (
                'SELECT seller_id, shop_name, seller_state, seller_status, monthly_strikes, late_handovers, total_fines, payout_balance '
                "FROM V_SELLER_SLA_SUMMARY WHERE seller_status = 'SUSPENDED' "
                'ORDER BY monthly_strikes DESC, total_fines DESC'
            )
        return (
            'SELECT seller_id, shop_name, seller_state, seller_status, monthly_strikes, total_orders, late_handovers, total_fines, payout_balance '
            'FROM V_SELLER_SLA_SUMMARY '
            'ORDER BY monthly_strikes DESC, late_handovers DESC, total_fines DESC'
        )

    if any(k in q for k in ('month', 'trend', 'day of week', 'weekday', 'handover hour', 'fulfillment')):
        return (
            'SELECT order_month, order_day_name, order_count, avg_handover_hours, avg_transit_days '
            'FROM V_MONTHLY_FULFILLMENT_TRENDS '
            'ORDER BY order_month DESC, order_count DESC'
        )

    if any(k in q for k in ('category', 'categories', 'state', 'review', 'score', 'average delivery', 'avg delivery')):
        return (
            'SELECT category_name, buyer_state, seller_state, total_orders, avg_delivery_days, late_orders, avg_review_score '
            'FROM V_DELIVERY_DELAY_STATS '
            'ORDER BY late_orders DESC, avg_delivery_days DESC'
        )

    if any(k in q for k in ('delay risk', 'warning', 'risk', 'predicted')):
        return (
            'SELECT order_id, order_status, promised_delivery_date, predicted_transit_days, delay_risk_flag, order_total '
            "FROM V_ORDER_TRACKING_SUMMARY WHERE delay_risk_flag = 'DELAY_RISK_WARNING' "
            'ORDER BY order_id DESC'
        )

    if any(k in q for k in ('order', 'shipment', 'delivery', 'delayed', 'late', 'voucher', 'transit')):
        if 'late' in q or 'delay' in q:
            return (
                'SELECT order_id, order_status, promised_delivery_date, actual_delivery_at, seller_late_flag, buyer_late_flag, order_total '
                "FROM V_ORDER_TRACKING_SUMMARY WHERE order_status = 'DELAYED' OR seller_late_flag = 'YES' OR buyer_late_flag = 'YES' "
                'ORDER BY order_id DESC'
            )
        return (
            'SELECT order_id, order_status, purchase_timestamp, promised_delivery_date, actual_delivery_at, delay_risk_flag, order_total '
            'FROM V_ORDER_TRACKING_SUMMARY '
            'ORDER BY order_id DESC'
        )

    return None


def _format_grounded_answer(rows: list[dict[str, Any]], views_used: list[str]) -> tuple[str, dict[str, Any]]:
    columns = list(rows[0].keys())
    table_rows = [[row.get(col) for col in columns] for row in rows]
    view_label = ', '.join(views_used)
    first_preview = ', '.join(f'{col}={rows[0].get(col)}' for col in columns[:4])
    answer = f'Found {len(rows)} record(s) from {view_label}. Top result: {first_preview}.'
    return answer, {'columns': columns, 'rows': table_rows}


def answer_question(user: dict[str, Any], prompt: str) -> dict[str, Any]:
    """Translate NL prompt -> validated SELECT over V_* views -> Oracle query -> grounded answer."""
    clean_prompt = (prompt or '').strip()
    if not clean_prompt:
        return {'ok': True, 'answer': NOT_AVAILABLE_MSG, 'table': None}

    candidate_sql = _try_llm_nl_to_sql(clean_prompt)
    if candidate_sql is None:
        candidate_sql = plan_deterministic_sql(clean_prompt)

    if not candidate_sql:
        return {'ok': True, 'answer': NOT_AVAILABLE_MSG, 'table': None}

    try:
        validated_sql, views_used = validate_readonly_sql(candidate_sql)
        scoped_sql, bind_params = apply_role_scope(validated_sql, views_used, user)
    except SqlFirewallError:
        return {'ok': True, 'answer': NOT_AVAILABLE_MSG, 'table': None}

    rows = oracle_service.fetch_all(scoped_sql, bind_params)
    if not rows:
        return {'ok': True, 'answer': NOT_AVAILABLE_MSG, 'table': None}

    answer, table = _format_grounded_answer(rows, views_used)
    return {
        'ok': True,
        'answer': answer,
        'table': table,
        'views': views_used,
    }
