import secrets
import hashlib

from argon2 import PasswordHasher
from argon2.exceptions import (
    VerifyMismatchError,
    VerificationError,
    InvalidHashError
)

from Backend.db import db_cursor


# Security configuration

password_hasher = PasswordHasher()

SESSION_DURATION_HOURS = 8
MAX_LOGIN_ATTEMPTS = 5
LOCK_DURATION_MINUTES = 15


# ==========================================
# PASSWORD MANAGEMENT
# ==========================================

def hash_password(password: str) -> str:
    return password_hasher.hash(password)


def verify_password(password: str, password_hash: str) -> bool:

    if not password_hash:
        return False

    try:
        return password_hasher.verify(
            password_hash,
            password
        )

    except (
        VerifyMismatchError,
        VerificationError,
        InvalidHashError
    ):
        return False


# ==========================================
# SESSION TOKEN MANAGEMENT
# ==========================================

def hash_token(token: str) -> str:

    return hashlib.sha256(
        token.encode("utf-8")
    ).hexdigest()


def create_session(user_id: int) -> str:

    token = secrets.token_urlsafe(32)
    token_hash = hash_token(token)

    with db_cursor(autocommit=True) as (_, cur):

        cur.execute("""
            INSERT INTO APP_SESSIONS (
                USER_ID,
                TOKEN_HASH,
                CREATED_AT,
                EXPIRES_AT
            )
            VALUES (
                :user_id,
                :token_hash,
                SYSTIMESTAMP,
                SYSTIMESTAMP +
                NUMTODSINTERVAL(:hours, 'HOUR')
            )
        """, {
            "user_id": user_id,
            "token_hash": token_hash,
            "hours": SESSION_DURATION_HOURS
        })

    return token


# ==========================================
# SESSION VALIDATION
# ==========================================

def get_session_user(token: str):

    if not token:
        return None

    token_hash = hash_token(token)

    with db_cursor() as (_, cur):

        cur.execute("""
            SELECT U.USER_ID,
                   U.USERNAME,
                   U.FULL_NAME,
                   U.ROLE_CODE,
                   U.FACILITY_ID
            FROM APP_SESSIONS S
            JOIN APP_USERS U
              ON U.USER_ID = S.USER_ID
            WHERE S.TOKEN_HASH = :token_hash
              AND S.REVOKED_AT IS NULL
              AND S.EXPIRES_AT > SYSTIMESTAMP
              AND U.ACCOUNT_STATUS = 'ACTIVE'
              AND (
                  U.LOCKED_UNTIL IS NULL
                  OR U.LOCKED_UNTIL <= SYSTIMESTAMP
              )
        """, {
            "token_hash": token_hash
        })

        row = cur.fetchone()

        if not row:
            return None

        return {
            "user_id": row[0],
            "username": row[1],
            "full_name": row[2],
            "role_code": row[3],
            "facility_id": row[4]
        }


# ==========================================
# SESSION REVOCATION / LOGOUT
# ==========================================

def revoke_session(token: str):

    if not token:
        return

    with db_cursor(autocommit=True) as (_, cur):

        cur.execute("""
            UPDATE APP_SESSIONS
            SET REVOKED_AT = SYSTIMESTAMP
            WHERE TOKEN_HASH = :token_hash
              AND REVOKED_AT IS NULL
        """, {
            "token_hash": hash_token(token)
        })


# ==========================================
# USER AUTHENTICATION
# ==========================================

def authenticate_user(username: str, password: str):

    if not username or not password:
        return None

    with db_cursor(autocommit=True) as (_, cur):

        cur.execute("""
            SELECT USER_ID,
                   USERNAME,
                   PASSWORD_HASH,
                   ROLE_CODE,
                   ACCOUNT_STATUS,
                   FAILED_LOGIN_ATTEMPTS,
                   CASE
                       WHEN LOCKED_UNTIL > SYSTIMESTAMP
                       THEN 1
                       ELSE 0
                   END,
                   CASE
                       WHEN LOCKED_UNTIL IS NOT NULL
                        AND LOCKED_UNTIL <= SYSTIMESTAMP
                       THEN 1
                       ELSE 0
                   END
            FROM APP_USERS
            WHERE USERNAME = :username
            FOR UPDATE
        """, {
            "username": username.strip()
        })

        row = cur.fetchone()

        if not row:
            return None

        (
            user_id,
            username,
            password_hash,
            role_code,
            status,
            attempts,
            locked,
            lock_expired
        ) = row

        # Reject inactive or locked accounts

        if status != "ACTIVE" or locked:
            return None

        # Reset expired account lock

        if lock_expired:

            cur.execute("""
                UPDATE APP_USERS
                SET FAILED_LOGIN_ATTEMPTS = 0,
                    LOCKED_UNTIL = NULL
                WHERE USER_ID = :user_id
            """, {
                "user_id": user_id
            })

            attempts = 0

        # Verify password

        if not verify_password(password, password_hash):

            cur.execute("""
                UPDATE APP_USERS
                SET FAILED_LOGIN_ATTEMPTS =
                    FAILED_LOGIN_ATTEMPTS + 1,

                    LOCKED_UNTIL =
                    CASE
                        WHEN FAILED_LOGIN_ATTEMPTS + 1
                             >= :max_attempts
                        THEN SYSTIMESTAMP +
                             NUMTODSINTERVAL(
                                 :lock_minutes, 'MINUTE'
                             )
                        ELSE NULL
                    END

                WHERE USER_ID = :user_id
            """, {
                "max_attempts": MAX_LOGIN_ATTEMPTS,
                "lock_minutes": LOCK_DURATION_MINUTES,
                "user_id": user_id
            })

            return None

        # Successful login

        cur.execute("""
            UPDATE APP_USERS
            SET FAILED_LOGIN_ATTEMPTS = 0,
                LOCKED_UNTIL = NULL,
                LAST_LOGIN_AT = SYSTIMESTAMP
            WHERE USER_ID = :user_id
        """, {
            "user_id": user_id
        })

    return {
        "user_id": user_id,
        "username": username,
        "role_code": role_code
    }