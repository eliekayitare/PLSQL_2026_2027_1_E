"""Shared helpers for the CineRate notebooks.

Credentials are read from environment variables (see ../.env.example).
Nothing here contains a password and nothing here contains a business rule:
the notebooks only READ views, or call PL/SQL procedures to store predictions.
"""
import os

import pandas as pd

FIGURES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "figures")
os.makedirs(FIGURES, exist_ok=True)


def connect(user_env="CINERATE_USER", password_env="CINERATE_PASSWORD"):
    """Open an Oracle connection with the user / password found in the environment."""
    import oracledb

    return oracledb.connect(
        user=os.environ[user_env],
        password=os.environ[password_env],
        dsn=os.environ.get("ORACLE_DSN", "localhost:1521/XEPDB1"),
    )


def query_df(conn, sql, params=None):
    """Run a SELECT and return a DataFrame with lower-case column names."""
    cur = conn.cursor()
    try:
        cur.execute(sql, params or {})
        cols = [c[0].lower() for c in cur.description]
        rows = cur.fetchall()
    finally:
        cur.close()
    return pd.DataFrame(rows, columns=cols)


def load_ratings(conn=None):
    """APPROVED ratings as (viewer_id, movie_id, rating, rated_at).

    Source: Oracle table RATINGS. Set USE_FILES=1 and ML_DIR=<folder> to read the raw
    MovieLens u.data file instead (only for working without the database).
    """
    if os.environ.get("USE_FILES") == "1":
        path = os.path.join(os.environ["ML_DIR"], "u.data")
        df = pd.read_csv(path, sep="\t", names=["viewer_id", "movie_id", "rating", "ts"])
        df["rated_at"] = pd.to_datetime(df["ts"], unit="s")
        return df[["viewer_id", "movie_id", "rating", "rated_at"]]
    df = query_df(
        conn,
        "SELECT viewer_id, movie_id, rating, rated_at FROM ratings WHERE status = 'APPROVED'",
    )
    df["rated_at"] = pd.to_datetime(df["rated_at"])
    return df
