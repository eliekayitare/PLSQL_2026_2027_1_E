"""
AgriFin Oracle Connection Manager
All DB interactions go through stored procedures and views ONLY.
"""
import oracledb
from contextlib import contextmanager

# ── Connection config ─────────────────────────────────────────────────────────
DSN = oracledb.makedsn("localhost", 1521, service_name="XEPDB1")
_pool = None


def init_pool():
    global _pool
    if _pool is None:
        _pool = oracledb.create_pool(
            user="agrifin", password="agrifin123",
            dsn=DSN, min=1, max=5, increment=1
        )


@contextmanager
def get_conn():
    init_pool()
    conn = _pool.acquire()
    try:
        yield conn
    finally:
        _pool.release(conn)


# ── Auth ──────────────────────────────────────────────────────────────────────
def authenticate(username: str, password: str) -> dict | None:
    """Returns {user_id, username, role} or None on failure."""
    sql = """
        SELECT user_id, username, role
        FROM user_accounts
        WHERE username = :u
          AND password_hash = STANDARD_HASH(:p, 'SHA256')
          AND is_active = 'Y'
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, u=username, p=password)
            row = cur.fetchone()
            if row:
                return {"user_id": row[0], "username": row[1], "role": row[2]}
    return None


# ── Farmer procedures ─────────────────────────────────────────────────────────
def submit_harvest(farmer_id, market, commodity, qty, price, harvest_date):
    """Calls agrifin_utils_pkg.pr_submit_harvest — all validation in PL/SQL."""
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.callproc("agrifin_utils_pkg.pr_submit_harvest", [
                farmer_id, market, commodity, qty, price, harvest_date
            ])
        conn.commit()


def apply_loan(farmer_id, harvest_id, amount, months):
    """Calls agrifin_utils_pkg.pr_apply_loan — all validation in PL/SQL."""
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.callproc("agrifin_utils_pkg.pr_apply_loan", [
                farmer_id, harvest_id, amount, months
            ])
        conn.commit()


# ── Farmer views ──────────────────────────────────────────────────────────────
def get_farmer_harvests(farmer_id: int) -> list[dict]:
    sql = """
        SELECT harvest_id, market_name, commodity,
               quantity_kg, price_per_kg, harvest_date, status
        FROM vw_farmer_harvests
        WHERE farmer_id = :fid
        ORDER BY harvest_date DESC
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, fid=farmer_id)
            cols = [c[0].lower() for c in cur.description]
            return [dict(zip(cols, r)) for r in cur.fetchall()]


def get_farmer_loans(farmer_id: int) -> list[dict]:
    sql = """
        SELECT loan_id, harvest_id, amount_requested, amount_approved,
               interest_rate, term_months, status, applied_at
        FROM loans
        WHERE farmer_id = :fid
        ORDER BY applied_at DESC
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, fid=farmer_id)
            cols = [c[0].lower() for c in cur.description]
            return [dict(zip(cols, r)) for r in cur.fetchall()]


def get_farmer_credit_score(farmer_id: int) -> int:
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT credit_score FROM farmers WHERE farmer_id = :fid", fid=farmer_id)
            row = cur.fetchone()
            return row[0] if row else 0


def get_farmer_id_for_user(user_id: int) -> int | None:
    """Assumes user_accounts.farmer_id FK exists."""
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT farmer_id FROM user_accounts WHERE user_id = :uid", uid=user_id)
            row = cur.fetchone()
            return row[0] if row else None


# ── Officer views ─────────────────────────────────────────────────────────────
def get_pending_harvests() -> list[dict]:
    sql = """
        SELECT h.harvest_id, f.full_name, f.district,
               h.market_name, h.commodity, h.quantity_kg,
               h.price_per_kg, h.harvest_date, h.status
        FROM vw_pending_loan_review h
        JOIN farmers f ON h.farmer_id = f.farmer_id
        ORDER BY h.harvest_date DESC
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)
            cols = [c[0].lower() for c in cur.description]
            return [dict(zip(cols, r)) for r in cur.fetchall()]


def verify_harvest(harvest_id: int, new_status: str):
    """Direct UPDATE — status change triggers audit log automatically."""
    sql = "UPDATE harvests SET status = :s WHERE harvest_id = :hid"
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, s=new_status, hid=harvest_id)
        conn.commit()


def get_price_alerts() -> list[dict]:
    sql = """
        SELECT a.alert_id, h.commodity, h.market_name,
               a.submitted_price, a.wfp_avg_price,
               a.deviation_pct, a.resolution
        FROM price_deviation_alerts a
        JOIN harvests h ON a.harvest_id = h.harvest_id
        ORDER BY a.deviation_pct DESC
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)
            cols = [c[0].lower() for c in cur.description]
            return [dict(zip(cols, r)) for r in cur.fetchall()]


# ── Admin views ───────────────────────────────────────────────────────────────
def get_audit_trail(limit: int = 200) -> list[dict]:
    sql = """
        SELECT audit_id, table_name, record_id, action,
               old_values, new_values, changed_by, changed_at
        FROM transaction_audit
        ORDER BY changed_at DESC
        FETCH FIRST :n ROWS ONLY
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, n=limit)
            cols = [c[0].lower() for c in cur.description]
            return [dict(zip(cols, r)) for r in cur.fetchall()]


def get_district_portfolio() -> list[dict]:
    sql = """
        SELECT f.district,
               COUNT(DISTINCT f.farmer_id)  AS farmers,
               COUNT(l.loan_id)             AS loans,
               NVL(SUM(l.amount_approved), 0) AS total_approved
        FROM farmers f
        LEFT JOIN loans l ON f.farmer_id = l.farmer_id
        GROUP BY f.district
        ORDER BY total_approved DESC
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)
            cols = [c[0].lower() for c in cur.description]
            return [dict(zip(cols, r)) for r in cur.fetchall()]


def get_system_stats() -> dict:
    sql = """
        SELECT
            (SELECT COUNT(*) FROM farmers WHERE status='ACTIVE')   AS active_farmers,
            (SELECT COUNT(*) FROM harvests WHERE status='PENDING')  AS pending_harvests,
            (SELECT COUNT(*) FROM loans WHERE status='APPLICATION') AS pending_loans,
            (SELECT NVL(SUM(amount_approved),0) FROM loans WHERE status='APPROVED') AS portfolio_rwf
        FROM dual
    """
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)
            cols = [c[0].lower() for c in cur.description]
            return dict(zip(cols, cur.fetchone()))
