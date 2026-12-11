"""Reusable Oracle-backed authentication helpers for the Flask API."""

from functools import wraps
from typing import Callable

from flask import g, jsonify, request
import oracledb

from database import main_connection

SESSION_COOKIE = "hehe_session"
CSRF_COOKIE = "hehe_csrf"


def oracle_code(error: Exception) -> int | None:
    """Return an Oracle error number without exposing database details."""
    value = getattr(error, "args", ())
    if value and hasattr(value[0], "code"):
        return value[0].code
    return None


def public_user(cursor, user_id: int) -> dict:
    cursor.execute(
        """
        SELECT u.user_id, u.username, u.full_name, r.role_name,
               u.district_id, d.district_name
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
        LEFT JOIN districts d ON d.district_id = u.district_id
        WHERE u.user_id = :user_id AND u.status = 'ACTIVE'
        """,
        user_id=user_id,
    )
    row = cursor.fetchone()
    if row is None:
        raise LookupError("active account not found")
    return {
        "user_id": row[0],
        "username": row[1],
        "full_name": row[2],
        "role": row[3],
        "district_id": row[4],
        "district_name": row[5],
    }


def login_user(username: str, password: str) -> tuple[dict, str, object]:
    with main_connection() as connection:
        cursor = connection.cursor()
        token = cursor.var(str, size=128)
        expires_at = cursor.var(oracledb.DB_TYPE_TIMESTAMP_TZ)
        cursor.callproc(
            "pkg_rw_security.login_session",
            [username.strip(), password, token, expires_at],
        )
        user_id = cursor.var(int)
        cursor.execute(
            "BEGIN :user_id := pkg_rw_security.current_user_id; END;",
            user_id=user_id,
        )
        user = public_user(cursor, user_id.getvalue())
        return user, token.getvalue(), expires_at.getvalue()


def _authenticate_on_connection(connection) -> dict:
    token = request.cookies.get(SESSION_COOKIE)
    if not token:
        raise PermissionError
    cursor = connection.cursor()
    cursor.callproc("pkg_rw_security.authenticate_session", [token])
    user_id = cursor.var(int)
    cursor.execute(
        "BEGIN :user_id := pkg_rw_security.current_user_id; END;",
        user_id=user_id,
    )
    return public_user(cursor, user_id.getvalue())


def authenticate_request(connection=None) -> dict:
    if connection is not None:
        return _authenticate_on_connection(connection)
    with main_connection() as owned_connection:
        return _authenticate_on_connection(owned_connection)


def logout_user(token: str | None) -> None:
    with main_connection() as connection:
        connection.cursor().callproc("pkg_rw_security.logout_session", [token])


def require_authentication(view: Callable):
    @wraps(view)
    def wrapped(*args, **kwargs):
        try:
            with main_connection() as connection:
                g.current_user = authenticate_request(connection)
                g.auth_connection = connection
                return view(*args, **kwargs)
        except PermissionError:
            return jsonify({"error": "Authentication required."}), 401
        except Exception as error:
            if oracle_code(error) in {20002, 20003, -20002, -20003}:
                return jsonify({"error": "Authentication required."}), 401
            return jsonify({"error": "Authentication service unavailable."}), 503
        finally:
            g.pop("auth_connection", None)
            g.pop("current_user", None)

    return wrapped


def require_role(role: str):
    return require_roles(role)


def require_roles(*roles: str):
    def decorator(view: Callable):
        @wraps(view)
        @require_authentication
        def wrapped(*args, **kwargs):
            if g.current_user["role"] not in roles:
                return jsonify({"error": "You are not authorized for this operation."}), 403
            return view(*args, **kwargs)

        return wrapped

    return decorator


def require_district(view: Callable):
    @wraps(view)
    @require_authentication
    def wrapped(district_id: int, *args, **kwargs):
        user = g.current_user
        if user["role"] != "OFFICER" or user["district_id"] != district_id:
            return jsonify({"error": "You are not authorized for this district."}), 403
        return view(district_id, *args, **kwargs)

    return wrapped


def require_csrf(view: Callable):
    @wraps(view)
    def wrapped(*args, **kwargs):
        cookie = request.cookies.get(CSRF_COOKIE)
        header = request.headers.get("X-CSRF-Token")
        if not cookie or not header or cookie != header:
            return jsonify({"error": "CSRF token is required."}), 403
        return view(*args, **kwargs)
    return wrapped
