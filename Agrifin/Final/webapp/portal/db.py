import hashlib
import logging
import re
from contextlib import contextmanager
from threading import Lock

import oracledb
from django.conf import settings

logger = logging.getLogger(__name__)

_pool = None
_pool_lock = Lock()


class OracleConfigurationError(RuntimeError):
    pass


def get_pool():
    global _pool
    if _pool is None:
        with _pool_lock:
            if _pool is None:
                missing = [
                    name
                    for name, value in (
                        ("ORACLE_DSN", settings.ORACLE_DSN),
                        ("ORACLE_USER", settings.ORACLE_USER),
                        ("ORACLE_PASSWORD", settings.ORACLE_PASSWORD),
                    )
                    if not value
                ]
                if missing:
                    raise OracleConfigurationError(
                        "Missing Oracle settings: " + ", ".join(missing)
                    )
                _pool = oracledb.create_pool(
                    user=settings.ORACLE_USER,
                    password=settings.ORACLE_PASSWORD,
                    dsn=settings.ORACLE_DSN,
                    min=settings.ORACLE_POOL_MIN,
                    max=settings.ORACLE_POOL_MAX,
                    increment=1,
                    getmode=oracledb.POOL_GETMODE_WAIT,
                )
    return _pool


@contextmanager
def oracle_connection():
    pool = get_pool()
    connection = pool.acquire()
    try:
        yield connection
    finally:
        connection.close()


def oracle_error_code(error):
    match = re.search(r"ORA-(\d{5})", str(error))
    if match:
        return int(match.group(1))

    candidates = [error, *getattr(error, "args", ())]
    for candidate in candidates:
        code = getattr(candidate, "code", None)
        if code is not None:
            return abs(int(code))
    return None


@contextmanager
def authenticated_connection(token_hex):
    try:
        token = bytes.fromhex(token_hex)
    except (TypeError, ValueError):
        raise oracledb.DatabaseError("ORA-20009: Invalid application session.") from None
    if len(token) != 32:
        raise oracledb.DatabaseError("ORA-20009: Invalid application session.")

    session_hash = hashlib.sha256(token).digest()
    pool = get_pool()
    connection = pool.acquire()
    session_set = False
    discard_connection = False
    try:
        with connection.cursor() as cursor:
            cursor.callproc("AGRIFIN_AUTH_PKG.SET_CURRENT_SESSION", [session_hash])
        session_set = True
        yield connection
    finally:
        if session_set:
            try:
                with connection.cursor() as cursor:
                    cursor.callproc("AGRIFIN_AUTH_PKG.CLEAR_CURRENT_SESSION")
            except oracledb.DatabaseError:
                logger.exception("Could not clear Oracle application session context.")
                discard_connection = True
        if discard_connection:
            pool.drop(connection)
        else:
            connection.close()
