
import os
import oracledb
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError, VerificationError, InvalidHashError


# ============================================================
# COMMODITYIQ AUTHENTICATION SERVICE
# Uses COMMODITY_APP least-privilege database account.
# Never reuses AI_READONLY credentials.
# ============================================================

_ph = PasswordHasher()


def _get_auth_connection():
    username = os.getenv("APP_DB_USER")
    password = os.getenv("APP_DB_PASSWORD")
    dsn = os.getenv("APP_DB_DSN")

    if not all([username, password, dsn]):
        raise RuntimeError(
            "Authentication database environment variables are missing "
            "(APP_DB_USER, APP_DB_PASSWORD, APP_DB_DSN)."
        )

    return oracledb.connect(user=username, password=password, dsn=dsn)


def authenticate_user(username: str, password: str) -> dict | None:
    """
    Verify username and password against APP_USERS.

    Returns a dict with user_id, username, full_name on success.
    Returns None on any failure (wrong password, unknown user,
    inactive account, missing permission, or database error).

    Never reveals which specific check failed to the caller.
    """
    if not username or not password:
        return None

    try:
        with _get_auth_connection() as conn:
            with conn.cursor() as cur:

                # Fetch only the fields needed for authentication.
                # Reads from the restricted view — COMMODITY_APP has
                # no direct SELECT on APP_USERS (see script 62).
                cur.execute(
                    """
                    SELECT user_id, username, full_name,
                           password_hash, is_active
                    FROM commodity_project.vw_commodity_app_login
                    WHERE username = :uname
                    """,
                    uname=username.strip(),
                )
                row = cur.fetchone()

        if row is None:
            return None

        user_id, db_username, full_name, stored_hash, is_active = row

        # Reject inactive accounts before touching the hash.
        if is_active != "Y":
            return None

        # Argon2id verification — never compare hashes directly.
        try:
            _ph.verify(stored_hash, password)
        except (VerifyMismatchError, VerificationError, InvalidHashError):
            return None

        # Verify VIEW_PRICE_DATA permission via SECURITY_PKG.
        if not _check_permission(user_id, "VIEW_PRICE_DATA"):
            return None

        # Update last-login timestamp (best-effort; never blocks login).
        _update_last_login(user_id)

        return {
            "user_id": int(user_id),
            "username": db_username,
            "full_name": full_name,
        }

    except RuntimeError:
        # Missing env vars — fail safely.
        return None
    except Exception:
        # Any Oracle error — fail safely, deny access.
        return None


def _check_permission(user_id: int, permission_code: str) -> bool:
    """
    Call SECURITY_PKG.REQUIRE_PERMISSION.
    Returns True if the user has the permission, False otherwise.
    """
    try:
        with _get_auth_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "commodity_project.security_pkg.require_permission",
                    [user_id, permission_code],
                )
        return True
    except oracledb.DatabaseError as exc:
        error_obj, = exc.args
        # ORA-20003 = permission denied; ORA-20001/20002 = user issues.
        if error_obj.code in (20001, 20002, 20003):
            return False
        return False
    except Exception:
        return False


def _update_last_login(user_id: int) -> None:
    """Update LAST_LOGIN_AT. Silently ignored on any error."""
    try:
        with _get_auth_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    UPDATE commodity_project.app_users
                    SET last_login_at = SYSTIMESTAMP
                    WHERE user_id = :uid
                    """,
                    uid=user_id,
                )
            conn.commit()
    except Exception:
        pass
