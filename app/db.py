"""
db.py - thin Oracle access layer for the RSAMS website.

The website connects as RSAMS_APP, an account that can ONLY execute the
PL/SQL packages: every rule, role check and validation happens in PL/SQL.
This module just calls procedures/functions, returns ref cursors as
DataFrames, captures DBMS_OUTPUT and turns ORA-200xx errors into the clear
messages written by PKG_ERR.
"""
from __future__ import annotations

import os
import re
from pathlib import Path

import oracledb
import pandas as pd

try:
    from dotenv import load_dotenv
    load_dotenv(Path(__file__).resolve().parent.parent / ".env")
except ImportError:
    pass

DSN = os.environ.get("ORACLE_DSN", "localhost:1521/XEPDB1")


class RsamsError(Exception):
    """A business-rule / access error raised by the PL/SQL layer."""

    def __init__(self, code: int | None, message: str):
        super().__init__(message)
        self.code = code
        self.message = message


def _friendly(exc: oracledb.DatabaseError) -> RsamsError:
    err = exc.args[0]
    full = getattr(err, "message", str(err))
    m = re.search(r"ORA-(20\d{3}): (.*?)(?:\nORA-\d{5}|$)", full, re.S)
    if m:
        return RsamsError(-int(m.group(1)), m.group(2).strip())
    first = full.splitlines()[0] if full else str(err)
    return RsamsError(getattr(err, "code", None), f"Database error: {first}")


def connect(kind: str = "app") -> oracledb.Connection:
    """kind = 'app' (packages only) or 'ai' (read-only views)."""
    user = os.environ.get(f"RSAMS_{kind.upper()}_USER")
    password = os.environ.get(f"RSAMS_{kind.upper()}_PASSWORD")
    if not user or not password:
        raise RuntimeError("No database credentials: create the .env file (tools\\build_database.bat writes it, "
                           "or copy .env.example).")
    conn = oracledb.connect(user=user, password=password, dsn=DSN)
    with conn.cursor() as cur:
        cur.execute("ALTER SESSION SET CURRENT_SCHEMA = RSAMS")
        if kind == "app":
            cur.callproc("dbms_output.enable", [None])
    return conn


def _output(cur) -> list[str]:
    lines = []
    line_var = cur.var(str)
    status_var = cur.var(int)
    while True:
        cur.callproc("dbms_output.get_line", (line_var, status_var))
        if status_var.getvalue() != 0:
            break
        lines.append(line_var.getvalue() or "")
    return lines


def call(conn, proc: str, args: list | None = None, kwargs: dict | None = None) -> list[str]:
    """Run a PL/SQL procedure; returns its DBMS_OUTPUT lines."""
    with conn.cursor() as cur:
        try:
            cur.callproc(proc, args or [], kwargs or {})
        except oracledb.DatabaseError as exc:
            _output(cur)
            raise _friendly(exc) from None
        return _output(cur)


def call_func(conn, func: str, return_type, args: list | None = None):
    with conn.cursor() as cur:
        try:
            return cur.callfunc(func, return_type, args or [])
        except oracledb.DatabaseError as exc:
            raise _friendly(exc) from None


def frame(conn, func: str, args: list | None = None) -> pd.DataFrame:
    """Call a PL/SQL function that returns SYS_REFCURSOR and return a DataFrame."""
    with conn.cursor() as cur:
        try:
            rc = cur.callfunc(func, oracledb.DB_TYPE_CURSOR, args or [])
            rows = rc.fetchall()
            cols = [d[0].lower() for d in rc.description]
        except oracledb.DatabaseError as exc:
            raise _friendly(exc) from None
    return pd.DataFrame(rows, columns=cols)


def ai_query(sql: str, max_rows: int = 200) -> pd.DataFrame:
    """Run an already-validated SELECT as the read-only RSAMS_AI account."""
    with connect("ai") as conn, conn.cursor() as cur:
        try:
            cur.execute(sql)
            rows = cur.fetchmany(max_rows)
            cols = [d[0].lower() for d in cur.description]
        except oracledb.DatabaseError as exc:
            raise _friendly(exc) from None
    return pd.DataFrame(rows, columns=cols)


def ai_schema() -> dict[str, list[tuple[str, str]]]:
    """Columns of the V_AI_* views the chatbot account can see."""
    sql = """SELECT table_name, column_name, data_type FROM all_tab_columns
              WHERE owner = 'RSAMS' AND table_name LIKE 'V\\_AI\\_%' ESCAPE '\\'
              ORDER BY table_name, column_id"""
    out: dict[str, list[tuple[str, str]]] = {}
    with connect("ai") as conn, conn.cursor() as cur:
        cur.execute(sql)
        for t, c, d in cur:
            out.setdefault(t, []).append((c, d))
    return out


def ai_sample_values(schema: dict, limit: int = 25) -> dict[str, list[str]]:
    """Distinct values of the low-cardinality text columns (helps the model write correct filters)."""
    vals: dict[str, list[str]] = {}
    with connect("ai") as conn, conn.cursor() as cur:
        for view, cols in schema.items():
            for col, dtype in cols:
                if dtype != "VARCHAR2" or f"{col}" in vals:
                    continue
                cur.execute(f"SELECT COUNT(DISTINCT {col}) FROM {view}")
                if cur.fetchone()[0] <= limit:
                    cur.execute(f"SELECT DISTINCT {col} FROM {view} WHERE {col} IS NOT NULL ORDER BY 1")
                    vals[col] = [r[0] for r in cur]
    return vals
