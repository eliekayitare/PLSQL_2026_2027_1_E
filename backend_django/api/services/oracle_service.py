"""Thin-mode Oracle Database service, PL/SQL runner, and ORA error parser."""
from __future__ import annotations

import datetime
import decimal
import re
from contextlib import contextmanager
from typing import Any, Iterator

import oracledb
from django.conf import settings

_ORA_CODE_RE = re.compile(r'(ORA-\d{4,5})')
_DPY_CODE_RE = re.compile(r'(DPY-\d{4,5})')
_NOISE_LINE_RE = re.compile(r'^(ORA-06512|ORA-04088|Help:)\b', re.IGNORECASE)

_CONNECTIVITY_CODES = {'ORA-12154', 'ORA-12170', 'ORA-12514', 'ORA-12541', 'ORA-12545', 'ORA-01017', 'ORA-28000'}
_CONFLICT_CODES = {'ORA-00001', 'ORA-02292'}
_VALIDATION_CODES = {'ORA-01400', 'ORA-01438', 'ORA-01722', 'ORA-02290', 'ORA-02291', 'ORA-12899'}


class OracleServiceError(Exception):
    """Structured exception carrying a clean ORA/DPY code and HTTP status."""

    def __init__(self, message: str, code: str = 'ORACLE_ERROR', status: int = 400, raw: str = '') -> None:
        super().__init__(message)
        self.message = message
        self.code = code
        self.status = status
        self.raw = raw

    def to_payload(self) -> dict[str, Any]:
        payload: dict[str, Any] = {
            'ok': False,
            'error': self.message,
            'code': self.code,
        }
        if self.code.startswith('ORA-'):
            payload['ora_error'] = self.code
        return payload


def parse_oracle_error(exc: Exception) -> OracleServiceError:
    """Extract clean ORA-2000x / constraint message and appropriate HTTP status."""
    raw_msg = str(exc).strip()
    if getattr(exc, 'args', None):
        first_arg = exc.args[0]
        if hasattr(first_arg, 'message') and first_arg.message:
            raw_msg = str(first_arg.message).strip()

    # Prefer application-raised ORA-20xxx codes if wrapped inside a trigger error.
    all_ora = _ORA_CODE_RE.findall(raw_msg)
    app_ora = [c for c in all_ora if c.startswith('ORA-20')]
    dpy_codes = _DPY_CODE_RE.findall(raw_msg)

    if app_ora:
        code = app_ora[0]
    elif all_ora:
        code = all_ora[0]
    elif dpy_codes:
        code = dpy_codes[0]
    else:
        code = 'ORACLE_ERROR'

    # Prefer the line matching the selected code, skipping ORA-06512/ORA-04088 noise.
    lines = [ln.strip() for ln in raw_msg.splitlines() if ln.strip()]
    meaningful = [ln for ln in lines if not _NOISE_LINE_RE.match(ln)]
    matching = [ln for ln in meaningful if code in ln]
    chosen_line = matching[0] if matching else (meaningful[0] if meaningful else (lines[0] if lines else raw_msg))
    first_line = re.sub(r'^(ORA|DPY)-\d{4,5}:\s*', '', chosen_line).strip()
    if not first_line:
        first_line = 'Oracle database operation failed.'

    status = _map_ora_status(code, first_line)
    return OracleServiceError(message=first_line, code=code, status=status, raw=raw_msg)


def _map_ora_status(code: str, message: str) -> int:
    if code in _CONNECTIVITY_CODES or code.startswith('DPY-'):
        return 503
    if code == 'ORA-20001':
        lower = message.lower()
        if any(tok in lower for tok in ('invalid credentials', 'user not found', 'login failed')):
            return 401
        return 403
    if code.startswith('ORA-20'):
        return 400
    if code in _CONFLICT_CODES:
        return 409
    if code in _VALIDATION_CODES:
        return 400
    return 400 if code.startswith('ORA-') else 500


def serialize_value(val: Any) -> Any:
    """Convert Oracle driver values into JSON-serializable Python primitives."""
    if val is None:
        return None
    if isinstance(val, oracledb.LOB):
        return val.read()
    if isinstance(val, datetime.datetime):
        return val.isoformat()
    if isinstance(val, datetime.date):
        return val.isoformat()
    if isinstance(val, decimal.Decimal):
        return float(val)
    if isinstance(val, bytes):
        return val.decode('utf-8', errors='replace')
    return val


def _rows_to_dicts(cursor: oracledb.Cursor, rows: list[tuple[Any, ...]]) -> list[dict[str, Any]]:
    columns = [desc[0].lower() for desc in (cursor.description or [])]
    return [
        {col: serialize_value(val) for col, val in zip(columns, row)}
        for row in rows
    ]


def get_connection() -> oracledb.Connection:
    """Open a Thin-Mode Oracle connection using Django ORACLE_CONFIG."""
    cfg = getattr(settings, 'ORACLE_CONFIG', {})
    user = (cfg.get('user') or '').strip()
    password = cfg.get('password') or ''
    dsn = (cfg.get('dsn') or '').strip()
    if not user or not password or not dsn:
        raise OracleServiceError(
            'Oracle connection is not configured. Set ORACLE_USER, ORACLE_PASSWORD, and ORACLE_DSN in .env.',
            code='ORACLE_CONFIG_ERROR',
            status=503,
        )
    try:
        return oracledb.connect(user=user, password=password, dsn=dsn)
    except oracledb.DatabaseError as exc:
        raise parse_oracle_error(exc) from exc


@contextmanager
def oracle_connection() -> Iterator[oracledb.Connection]:
    """Context manager yielding an Oracle Thin-Mode connection and closing it cleanly."""
    conn = get_connection()
    try:
        yield conn
    except oracledb.DatabaseError as exc:
        try:
            conn.rollback()
        except Exception:
            pass
        raise parse_oracle_error(exc) from exc
    finally:
        try:
            conn.close()
        except Exception:
            pass


def fetch_all(sql: str, params: dict[str, Any] | list[Any] | tuple[Any, ...] | None = None) -> list[dict[str, Any]]:
    """Execute a read-only SELECT and return a list of lowercase-keyed dictionaries."""
    with oracle_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or {})
            rows = cur.fetchall()
            return _rows_to_dicts(cur, rows)


def fetch_one(sql: str, params: dict[str, Any] | list[Any] | tuple[Any, ...] | None = None) -> dict[str, Any] | None:
    """Execute a SELECT and return the first row as a dict, or None."""
    with oracle_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or {})
            row = cur.fetchone()
            if row is None:
                return None
            return _rows_to_dicts(cur, [row])[0]


def call_proc(
    proc_name: str,
    in_params: dict[str, Any] | None = None,
    out_types: dict[str, Any] | None = None,
    commit: bool = True,
) -> dict[str, Any]:
    """Call an Oracle PL/SQL stored procedure with keyword IN/OUT parameters.

    Commits ONLY when Oracle completes without error; rolls back otherwise.
    """
    with oracle_connection() as conn:
        with conn.cursor() as cur:
            kw_params: dict[str, Any] = dict(in_params or {})
            out_vars: dict[str, Any] = {}
            for name, ora_type in (out_types or {}).items():
                var = cur.var(ora_type)
                out_vars[name] = var
                kw_params[name] = var
            cur.callproc(proc_name, keyword_parameters=kw_params)
            if commit:
                conn.commit()
            return {name: serialize_value(var.getvalue()) for name, var in out_vars.items()}


def execute_plsql(
    plsql_block: str,
    bind_params: dict[str, Any] | None = None,
    out_types: dict[str, Any] | None = None,
    commit: bool = True,
) -> dict[str, Any]:
    """Execute an anonymous PL/SQL block with optional OUT bind variables."""
    with oracle_connection() as conn:
        with conn.cursor() as cur:
            binds: dict[str, Any] = dict(bind_params or {})
            out_vars: dict[str, Any] = {}
            for name, ora_type in (out_types or {}).items():
                var = cur.var(ora_type)
                out_vars[name] = var
                binds[name] = var
            cur.execute(plsql_block, binds)
            if commit:
                conn.commit()
            return {name: serialize_value(var.getvalue()) for name, var in out_vars.items()}


def execute_dml(
    sql: str,
    params: dict[str, Any] | list[Any] | tuple[Any, ...] | None = None,
    commit: bool = True,
) -> int:
    """Execute a DML statement (e.g. analytics prediction update) and return rowcount."""
    with oracle_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or {})
            count = cur.rowcount
            if commit:
                conn.commit()
            return count
