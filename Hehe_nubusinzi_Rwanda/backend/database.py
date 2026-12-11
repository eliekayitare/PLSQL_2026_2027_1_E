"""Short-lived, pooled Oracle connections for the application schemas."""

from contextlib import contextmanager
from threading import Lock
from typing import Iterator

import oracledb

from config import ai_database_settings, main_database_settings


_main_pool = None
_main_pool_lock = Lock()
_ai_pool = None
_ai_pool_lock = Lock()


def get_main_pool():
    global _main_pool
    if _main_pool is None:
        with _main_pool_lock:
            if _main_pool is None:
                _main_pool = oracledb.create_pool(
                    **main_database_settings(),
                    min=1,
                    max=4,
                    increment=1,
                    getmode=oracledb.POOL_GETMODE_WAIT,
                    wait_timeout=5000,
                    timeout=60,
                )
    return _main_pool


def get_main_connection() -> oracledb.Connection:
    connection = get_main_pool().acquire()
    # Prevent a pooled connection from retaining a previous PL/SQL package user.
    connection.call_timeout = 30000
    return connection


def get_ai_connection() -> oracledb.Connection:
    global _ai_pool
    if _ai_pool is None:
        with _ai_pool_lock:
            if _ai_pool is None:
                _ai_pool = oracledb.create_pool(
                    **ai_database_settings(),
                    min=1,
                    max=2,
                    increment=1,
                    getmode=oracledb.POOL_GETMODE_WAIT,
                    wait_timeout=5000,
                    timeout=60,
                )
    connection = _ai_pool.acquire()
    connection.call_timeout = 30000
    return connection


@contextmanager
def main_connection() -> Iterator[oracledb.Connection]:
    connection = get_main_connection()
    try:
        yield connection
    finally:
        try:
            try:
                connection.cursor().callproc("pkg_rw_security.logout")
            finally:
                connection.rollback()
        finally:
            get_main_pool().release(connection)


@contextmanager
def ai_connection() -> Iterator[oracledb.Connection]:
    connection = get_ai_connection()
    try:
        yield connection
    finally:
        try:
            connection.rollback()
        finally:
            _ai_pool.release(connection)
