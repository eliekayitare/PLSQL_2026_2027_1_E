import hashlib
import secrets
from datetime import datetime, timedelta, timezone

import oracledb
from django.conf import settings
from django.contrib.auth.hashers import check_password

from . import db


def authenticate_and_create_session(username, password):
    with db.oracle_connection() as connection:
        with connection.cursor() as cursor:
            try:
                password_hash = cursor.callfunc(
                    "AGRIFIN_AUTH_PKG.GET_PASSWORD_HASH",
                    str,
                    [username],
                )
            except oracledb.DatabaseError as error:
                if db.oracle_error_code(error) == 20009:
                    return None
                raise

            if not password_hash or not check_password(password, password_hash):
                return None

            token = secrets.token_bytes(32)
            token_hash = hashlib.sha256(token).digest()
            expires_at = datetime.now(timezone.utc) + timedelta(
                seconds=settings.SESSION_COOKIE_AGE
            )
            expires_at_var = cursor.var(oracledb.DB_TYPE_TIMESTAMP_TZ)
            expires_at_var.setvalue(0, expires_at)
            try:
                cursor.callproc(
                    "AGRIFIN_AUTH_PKG.REGISTER_SESSION",
                    [username, token_hash, expires_at_var],
                )
                connection.commit()
            except oracledb.DatabaseError:
                connection.rollback()
                raise

    return token.hex()


def load_current_principal(connection):
    with connection.cursor() as cursor:
        app_user_id = cursor.callfunc(
            "AGRIFIN_AUTH_PKG.GET_CURRENT_USER_ID",
            oracledb.DB_TYPE_NUMBER,
        )
        cursor.execute(
            """
            SELECT u.app_user_id, u.username, u.farmer_id, u.status AS user_status,
                   f.name AS farmer_name, f.status AS farmer_status,
                   f.district_id, d.district_name
            FROM app_users u
            LEFT JOIN farmers f ON f.farmer_id = u.farmer_id
            LEFT JOIN districts d ON d.district_id = f.district_id
            WHERE u.app_user_id = :app_user_id
            """,
            {"app_user_id": app_user_id},
        )
        row = cursor.fetchone()
        if row is None:
            return None
        identity = dict(zip((column[0].lower() for column in cursor.description), row))

        cursor.execute(
            """
            SELECT r.role_name
            FROM app_user_roles ur
            JOIN app_roles r ON r.role_id = ur.role_id
            WHERE ur.app_user_id = :app_user_id
              AND ur.is_active = 'Y'
            ORDER BY r.role_name
            """,
            {"app_user_id": app_user_id},
        )
        identity["roles"] = tuple(row[0] for row in cursor.fetchall())
        return identity


def revoke_session(token_hex):
    token = bytes.fromhex(token_hex)
    if len(token) != 32:
        return
    with db.oracle_connection() as connection:
        try:
            with connection.cursor() as cursor:
                cursor.callproc(
                    "AGRIFIN_AUTH_PKG.REVOKE_SESSION",
                    [hashlib.sha256(token).digest()],
                )
            connection.commit()
        except oracledb.DatabaseError:
            connection.rollback()
            raise
