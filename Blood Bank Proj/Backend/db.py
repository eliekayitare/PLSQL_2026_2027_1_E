import os
from contextlib import contextmanager
from typing import Any, Dict, List, Optional

import oracledb


# ==========================================
# DATABASE CONFIGURATION
# ==========================================

ORACLE_USER = os.getenv("ORACLE_USER", "BLOOD_BANK_PROJ")
ORACLE_PASSWORD = os.getenv("ORACLE_PASSWORD", "")
ORACLE_DSN = os.getenv("ORACLE_DSN", "localhost:1521/XEPDB1")


# ==========================================
# ROLE CONFIGURATION
# ==========================================


ROLE_CONFIG = {

    "admin": {
        "db_role": "SYSTEM_ADMIN",
        "label": "System Administrator",
        "can_write_inventory": False,
        "can_run_forecast": False,
        "can_manage_dispatch": False,
        "can_record_transfusion": False,
        "can_view_analytics": True,
        "can_view_requests": True,
        "can_create_requests": False,
        "can_review_requests": False,
        "can_manage_replenishment": False,
        "can_view_audit": True,
        "can_manage_users": False,
        "readonly_analytics": False,
    },

    "bb_officer": {
        "db_role": "BLOOD_BANK_OFFICER",
        "label": "Blood Bank Officer",
        "can_write_inventory": True,
        "can_run_forecast": False,
        "can_manage_dispatch": True,
        "can_record_transfusion": False,
        "can_view_analytics": True,
        "can_view_requests": True,
        "can_create_requests": False,
        "can_review_requests": True,
        "can_manage_replenishment": True,
        "can_view_audit": True,
        "can_manage_users": False,
        "readonly_analytics": False,
    },

    "clinician": {
        "db_role": "HOSPITAL_CLINICIAN",
        "label": "Hospital Clinician",
        "can_write_inventory": False,
        "can_run_forecast": False,
        "can_manage_dispatch": False,
        "can_record_transfusion": False,
        "can_view_analytics": True,
        "can_view_requests": True,
        "can_create_requests": True,
        "can_review_requests": False,
        "can_manage_replenishment": False,
        "can_view_audit": False,
        "can_manage_users": False,
        "readonly_analytics": False,
    },

    "ai_viewer": {
        "db_role": "ANALYST",
        "label": "AI / Analytics Viewer",
        "can_write_inventory": False,
        "can_run_forecast": False,
        "can_manage_dispatch": False,
        "can_record_transfusion": False,
        "can_view_analytics": True,
        "can_view_requests": False,
        "can_create_requests": False,
        "can_review_requests": False,
        "can_manage_replenishment": False,
        "can_view_audit": False,
        "can_manage_users": False,
        "readonly_analytics": True,
    },
}


# ==========================================
# DATABASE TO APPLICATION ROLE MAPPING
# ==========================================

ROLE_CODE_MAP = {
    "SYSTEM_ADMIN": "admin",
    "BLOOD_BANK_OFFICER": "bb_officer",
    "HOSPITAL_CLINICIAN": "clinician",
    "ANALYST": "ai_viewer",
}


# ==========================================
# ORACLE DATABASE CONNECTION
# ==========================================

def get_connection() -> oracledb.Connection:

    if not ORACLE_PASSWORD:
        raise RuntimeError(
            "ORACLE_PASSWORD environment variable is not set. "
            "Set ORACLE_PASSWORD before starting the backend."
        )

    return oracledb.connect(
        user=ORACLE_USER,
        password=ORACLE_PASSWORD,
        dsn=ORACLE_DSN,
    )


# ==========================================
# CONVERT DATABASE ROWS TO DICTIONARIES
# ==========================================

def rows_to_dicts(
    cursor: oracledb.Cursor
) -> List[Dict[str, Any]]:

    columns = [
        col[0].lower()
        for col in cursor.description
    ]

    results: List[Dict[str, Any]] = []

    for row in cursor.fetchall():

        item: Dict[str, Any] = {}

        for idx, col_name in enumerate(columns):

            val = row[idx]

            if hasattr(val, "isoformat"):
                val = val.isoformat()

            elif hasattr(val, "read"):
                val = val.read()

            item[col_name] = val

        results.append(item)

    return results


# ==========================================
# DATABASE CURSOR AND TRANSACTION MANAGEMENT
# ==========================================

@contextmanager
def db_cursor(autocommit: bool = False):

    conn = get_connection()
    cur = conn.cursor()

    try:

        cur.execute(
            "ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD'"
        )

        yield conn, cur

        if autocommit:
            conn.commit()

    except Exception:

        conn.rollback()
        raise

    finally:

        cur.close()
        conn.close()


# ==========================================
# DATABASE CONNECTION HEALTH CHECK
# ==========================================

def ping_database() -> Dict[str, Optional[str]]:

    with db_cursor() as (_, cur):

        cur.execute("""
            SELECT USER AS db_user,
                   SYS_CONTEXT(
                       'USERENV', 'CON_NAME'
                   ) AS container_name,
                   SYS_CONTEXT(
                       'USERENV', 'DB_NAME'
                   ) AS db_name
            FROM DUAL
        """)

        rows = rows_to_dicts(cur)

        return rows[0] if rows else {}