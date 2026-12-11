import os

import oracledb
import pandas as pd

DB_USER = os.environ.get("CW_DB_USER", "coldwatch_py")
DB_PASSWORD = os.environ.get("CW_DB_PASSWORD", "ColdWatchPy2026")
DB_DSN = os.environ.get("CW_DB_DSN", "localhost:1521/XEPDB1")


def get_connection():
    return oracledb.connect(user=DB_USER, password=DB_PASSWORD, dsn=DB_DSN)


def first_line(err):
    return str(err).splitlines()[0]


def read_output(cur):
    lines = []
    line = cur.var(str)
    status = cur.var(int)
    while True:
        cur.callproc("dbms_output.get_line", (line, status))
        if status.getvalue() != 0:
            break
        lines.append(line.getvalue() or "")
    return "\n".join(lines)


def call(procedure, params):
    with get_connection() as conn:
        cur = conn.cursor()
        cur.callproc("dbms_output.enable", [None])
        try:
            cur.callproc(procedure, params)
        except oracledb.DatabaseError as err:
            return False, first_line(err)
        return True, read_output(cur)


def login(username, password):
    with get_connection() as conn:
        cur = conn.cursor()
        user_id = cur.var(int)
        role = cur.var(str)
        try:
            cur.callproc("pkg_security.login", [username, password, user_id, role])
        except oracledb.DatabaseError as err:
            return False, first_line(err), None
        return True, user_id.getvalue(), role.getvalue()


def query(sql, params=None):
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute(sql, params or {})
        names = [col[0].lower() for col in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=names)


def value(sql, params=None):
    table = query(sql, params)
    if table.empty:
        return None
    return table.iloc[0, 0]
