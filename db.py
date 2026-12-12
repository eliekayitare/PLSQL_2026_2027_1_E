# =============================================================
# db.py
# Opens connections to Oracle for the Python parts.
#   connect("owner") -> rwanda_phl_v2  (EDA notebook)
#   connect("web")   -> phl_web        (website: packages only)
#   connect("ai")    -> phl_ai_reader  (chatbot: v_ai_* views only)
# Users and passwords come from the .env file, never from code.
# =============================================================

import os
from pathlib import Path

import oracledb
import pandas as pd
from dotenv import load_dotenv

# .env is in the same folder as this file
load_dotenv(Path(__file__).resolve().parent / ".env")

OWNER = "rwanda_phl_v2"            # the schema that owns everything
DSN = os.getenv("ORACLE_DSN", "localhost:1521/XEPDB1")


def connect(who):
    """Open a connection. who is 'owner', 'web' or 'ai'."""
    user = os.getenv(who.upper() + "_DB_USER")
    password = os.getenv(who.upper() + "_DB_PASSWORD")
    if not user or not password:
        raise EnvironmentError("Missing in .env: " + who.upper()
                               + "_DB_USER or " + who.upper() + "_DB_PASSWORD")
    return oracledb.connect(user=user, password=password, dsn=DSN)


def to_table(cursor):
    """Turn the rows of a cursor into a pandas table (DataFrame),
    with lower-case column names."""
    names = []
    for column in cursor.description:
        names.append(column[0].lower())
    return pd.DataFrame(cursor.fetchall(), columns=names)


def query(connection, sql, binds=None):
    """Run a SELECT and return its rows as a pandas table."""
    cursor = connection.cursor()
    cursor.execute(sql, binds or {})
    table = to_table(cursor)
    cursor.close()
    return table
