"""Shared Oracle DB connection and SQL script execution utilities."""
import os
import re
from pathlib import Path
import oracledb

ORACLE_USER = os.getenv("ORACLE_USER", "energy_app")
ORACLE_PASSWORD = os.getenv("ORACLE_PASSWORD", "Energy2026")
ORACLE_DSN = os.getenv("ORACLE_DSN", "localhost:1521/FREEPDB1")


def get_connection(user: str = ORACLE_USER, password: str = ORACLE_PASSWORD, dsn: str = ORACLE_DSN) -> oracledb.Connection:
    """Return a thin-mode Oracle connection."""
    return oracledb.connect(user=user, password=password, dsn=dsn)


def split_oracle_statements(sql_text: str) -> list[str]:
    """Split SQL*Plus-style scripts on '/' blocks and standalone ';' statements."""
  
    lines = []
    for line in sql_text.splitlines():
        stripped = line.strip()
        if re.match(r"^(SET\s+SERVEROUTPUT|SPOOL|PROMPT|EXIT)\b", stripped, re.IGNORECASE):
            continue
        lines.append(line)


    blocks = re.split(r"(?m)^\s*/\s*$", "\n".join(lines))
    statements: list[str] = []

    for block in blocks:
        cleaned = block.strip()
        if not cleaned:
            continue

        is_plsql = bool(
            re.match(
                r"^(?:--[^\n]*\n\s*)*(?:DECLARE|BEGIN|CREATE\s+(?:OR\s+REPLACE\s+)?(?:PACKAGE|TRIGGER|PROCEDURE|FUNCTION|TYPE))",
                cleaned,
                re.IGNORECASE,
            )
        )
        if is_plsql:
            statements.append(cleaned)
        else:
            # Split plain DDL/DML statements on ';'
            for part in cleaned.split(";"):
                stmt = part.strip()
                # Skip comment-only chunks
                non_comment = "\n".join(
                    ln for ln in stmt.splitlines() if not ln.strip().startswith("--")
                ).strip()
                if non_comment:
                    statements.append(stmt)
    return statements


def execute_sql_file(conn: oracledb.Connection, sql_path: Path) -> None:
    """Execute all statements in an Oracle SQL/PLSQL file."""
    sql_text = sql_path.read_text(encoding="utf-8")
    statements = split_oracle_statements(sql_text)
    with conn.cursor() as cur:
        for idx, stmt in enumerate(statements, start=1):
            try:
                cur.execute(stmt)
            except oracledb.DatabaseError as exc:
                preview = stmt[:160].replace("\n", " ")
                raise RuntimeError(f"Failed in {sql_path.name} stmt #{idx} ({preview}...): {exc}") from exc
    conn.commit()
