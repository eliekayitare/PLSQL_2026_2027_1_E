"""Authentication, signed bearer token management, and RBAC guards."""
from __future__ import annotations

import hashlib
import threading
import uuid
from functools import wraps
from typing import Any, Callable

import oracledb
from django.conf import settings
from django.core import signing
from django.http import HttpRequest, JsonResponse

from api.services import oracle_service

_TOKEN_SALT = 'ddsp-auth-token-v1'
_REVOKED_LOCK = threading.Lock()
_REVOKED_JTIS: set[str] = set()
_MAX_REVOKED = 10000


class AuthError(Exception):
    """Authentication or authorization failure with HTTP status and code."""

    def __init__(self, message: str, code: str = 'UNAUTHORIZED', status: int = 401) -> None:
        super().__init__(message)
        self.message = message
        self.code = code
        self.status = status

    def to_payload(self) -> dict[str, Any]:
        return {'ok': False, 'error': self.message, 'code': self.code}


def hash_password_sha256(password: str) -> str:
    """Hash a plaintext password to lowercase SHA-256 hex matching Oracle APP_USERS."""
    return hashlib.sha256(password.encode('utf-8')).hexdigest()


def _as_int_or_none(value: Any) -> int | None:
    if value is None or value == '':
        return None
    return int(value)


def issue_token(user: dict[str, Any]) -> str:
    """Create a signed, expiring bearer token containing user identity claims."""
    payload = {
        'uid': int(user['user_id']),
        'role': str(user['user_role']),
        'name': str(user['full_name']),
        'eid': _as_int_or_none(user.get('entity_id')),
        'jti': uuid.uuid4().hex,
    }
    return signing.dumps(payload, salt=_TOKEN_SALT)


def verify_token(token: str) -> dict[str, Any]:
    """Validate token signature, expiration, and revocation list."""
    if not token:
        raise AuthError('Authentication credentials were not provided.', code='UNAUTHORIZED', status=401)
    max_age = getattr(settings, 'AUTH_TOKEN_TTL_SECONDS', 43200)
    try:
        claims = signing.loads(token, salt=_TOKEN_SALT, max_age=max_age)
    except signing.SignatureExpired as exc:
        raise AuthError('Session token has expired. Please sign in again.', code='TOKEN_EXPIRED', status=401) from exc
    except signing.BadSignature as exc:
        raise AuthError('Invalid authentication token.', code='INVALID_TOKEN', status=401) from exc

    jti = claims.get('jti')
    if jti:
        with _REVOKED_LOCK:
            if jti in _REVOKED_JTIS:
                raise AuthError('Session has been logged out. Please sign in again.', code='TOKEN_REVOKED', status=401)
    return claims


def revoke_token(token: str) -> None:
    """Add token jti to the revocation set if signature is valid."""
    if not token:
        return
    try:
        claims = signing.loads(token, salt=_TOKEN_SALT, max_age=getattr(settings, 'AUTH_TOKEN_TTL_SECONDS', 43200))
    except signing.BadSignature:
        return
    jti = claims.get('jti')
    if jti:
        with _REVOKED_LOCK:
            if len(_REVOKED_JTIS) >= _MAX_REVOKED:
                _REVOKED_JTIS.clear()
            _REVOKED_JTIS.add(jti)


def clear_revoked_tokens() -> None:
    """Helper for test isolation."""
    with _REVOKED_LOCK:
        _REVOKED_JTIS.clear()


def extract_bearer_token(request: HttpRequest) -> str:
    """Extract bearer token from Authorization header."""
    header = request.META.get('HTTP_AUTHORIZATION', '') or ''
    parts = header.strip().split(None, 1)
    if len(parts) == 2 and parts[0].lower() == 'bearer':
        return parts[1].strip()
    return ''


def login_with_oracle(username: str, password: str) -> tuple[str, dict[str, Any]]:
    """Authenticate credentials against Oracle PKG_AUTH.authenticate_user."""
    clean_username = username.strip()
    if not clean_username or not password:
        raise AuthError('Username and password are required.', code='VALIDATION_ERROR', status=400)

    pw_hash = hash_password_sha256(password)
    out = oracle_service.call_proc(
        'pkg_auth.authenticate_user',
        in_params={
            'p_username': clean_username,
            'p_password_hash': pw_hash,
        },
        out_types={
            'o_user_id': oracledb.NUMBER,
            'o_user_role': oracledb.STRING,
            'o_full_name': oracledb.STRING,
            'o_entity_id': oracledb.NUMBER,
        },
        commit=True,
    )

    user = {
        'user_id': _as_int_or_none(out.get('o_user_id')),
        'full_name': out.get('o_full_name') or clean_username,
        'user_role': str(out.get('o_user_role') or '').upper(),
        'account_status': 'ACTIVE',
        'entity_id': _as_int_or_none(out.get('o_entity_id')),
    }
    token = issue_token(user)
    return token, user


def fetch_active_user(user_id: int, fallback_entity_id: int | None = None) -> dict[str, Any]:
    """Load user status and role entity mapping from Oracle APP_USERS."""
    row = oracle_service.fetch_one(
        """
        SELECT
            u.user_id,
            u.username,
            u.full_name,
            u.email,
            u.user_role,
            u.account_status,
            COALESCE(s.seller_id, c.customer_id, cp.courier_id) AS entity_id
        FROM app_users u
        LEFT JOIN sellers s ON s.user_id = u.user_id
        LEFT JOIN customers c ON c.user_id = u.user_id
        LEFT JOIN courier_partners cp ON cp.user_id = u.user_id
        WHERE u.user_id = :p_user_id
        """,
        {'p_user_id': int(user_id)},
    )
    if row is None:
        raise AuthError('Authenticated user no longer exists.', code='UNAUTHORIZED', status=401)

    status = str(row.get('account_status') or '').upper()
    if status != 'ACTIVE':
        raise AuthError(f'Access Denied: User account is {status}.', code='ORA-20001', status=403)

    entity_id = _as_int_or_none(row.get('entity_id'))
    if entity_id is None:
        entity_id = fallback_entity_id

    return {
        'user_id': int(row['user_id']),
        'username': row.get('username'),
        'full_name': row.get('full_name'),
        'email': row.get('email'),
        'user_role': str(row.get('user_role') or '').upper(),
        'account_status': status,
        'entity_id': entity_id,
    }


def authenticate_request(request: HttpRequest) -> dict[str, Any]:
    """Verify bearer token and confirm active Oracle user status."""
    token = extract_bearer_token(request)
    claims = verify_token(token)
    return fetch_active_user(int(claims['uid']), fallback_entity_id=_as_int_or_none(claims.get('eid')))


def require_auth(roles: tuple[str, ...] | list[str] | None = None) -> Callable[[Callable[..., JsonResponse]], Callable[..., JsonResponse]]:
    """Decorator enforcing bearer authentication, active status, and optional role RBAC."""
    allowed = {r.upper() for r in roles} if roles else None

    def decorator(view_fn: Callable[..., JsonResponse]) -> Callable[..., JsonResponse]:
        @wraps(view_fn)
        def wrapper(request: HttpRequest, *args: Any, **kwargs: Any) -> JsonResponse:
            try:
                user = authenticate_request(request)
            except AuthError as exc:
                return JsonResponse(exc.to_payload(), status=exc.status)
            except oracle_service.OracleServiceError as exc:
                return JsonResponse(exc.to_payload(), status=exc.status)

            if allowed is not None and user['user_role'] not in allowed:
                return JsonResponse(
                    {
                        'ok': False,
                        'error': f"Access Denied: Role {user['user_role']} is not permitted for this operation.",
                        'code': 'FORBIDDEN',
                    },
                    status=403,
                )

            setattr(request, 'auth_user', user)
            return view_fn(request, *args, **kwargs)

        return wrapper

    return decorator
