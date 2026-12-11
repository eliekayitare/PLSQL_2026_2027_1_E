"""Ask Your System - the grounded AI assistant (INSY 8311, requirement #9).

Design goals (in priority order)
1. NEVER change data and NEVER invent information.
2. Read ONLY from the analytical views listed in ALLOWED_VIEWS.
3. Work well even when no LLM is running (a local Ollama model is an optional upgrade).

How a question is answered
--------------------------
    question
       |  small-talk / help / write-attempt guard  (canned, no database access)
       v
    intent router  -> rules engine (keywords + slots)           [always available]
                   -> LLM router (picks an intent id from a closed catalogue) [if Ollama is up]
                   -> LLM text-to-SQL, heavily validated          [last resort, if Ollama is up]
       v
    parameterised, whitelisted SQL (views only)  -> read-only execution
       v
    deterministic answer composer  (facts computed from the returned rows)
       v
    optional LLM re-phrasing  -> accepted ONLY if every number in it appears in the data

Because the SQL for the known questions is built from a closed catalogue (slot values are
validated against whitelists before they are inserted), a small or misbehaving model can
never produce a wrong query for those questions, and the free-form SQL path is guarded by a
tokenising validator plus (on the embedded database) a read-only connection and a SQLite
authoriser that only permits reads of the whitelisted views.
"""
from __future__ import annotations

import json
import os
import re
import time
from dataclasses import dataclass, field
from typing import Any, Callable, Dict, List, Optional, Tuple

import pandas as pd
import requests

OLLAMA_BASE = os.getenv("OLLAMA_BASE", "http://127.0.0.1:11434")
OLLAMA_URL = os.getenv("OLLAMA_URL", OLLAMA_BASE.rstrip("/") + "/api/chat")
OLLAMA_TAGS_URL = os.getenv("OLLAMA_TAGS_URL", OLLAMA_BASE.rstrip("/") + "/api/tags")
OLLAMA_MODEL_ENV = os.getenv("OLLAMA_MODEL", "")
PREFERRED_MODELS = [
    "qwen2.5:7b", "qwen2.5-coder:7b", "llama3.1:8b", "qwen2.5:3b", "llama3.2:3b",
    "qwen2.5-coder:3b", "qwen2.5:1.5b", "qwen2.5-coder:1.5b",
]
MAX_ROWS = 200

# ---------------------------------------------------------------------------
# 1. The ONLY objects the assistant may read
# ---------------------------------------------------------------------------
ALLOWED_VIEWS: Dict[str, List[str]] = {
    "VW_Q1_HOURLY_BEHAVIOR_PEAKS": [
        "READING_HOUR", "BEHAVIOR_CATEGORY", "IS_PEAK_HOUR", "READING_COUNT", "AVG_KWH", "MAX_KWH", "TOTAL_KWH", "CONSUMPTION_RANK"
    ],
    "VW_Q2_HOUSEHOLD_APPLIANCE_IMPACT": [
        "CUSTOMER_TYPE", "HAS_EV", "HAS_SOLAR_PANEL", "CONTRACT_TYPE", "BILL_TIER_BRACKET",
        "HOUSEHOLD_MONTHS", "AVG_HOUSEHOLD_SIZE", "AVG_HOME_AREA_SQFT", "AVG_APPLIANCE_COUNT",
        "AVG_MONTHLY_KWH", "AVG_AC_USAGE_HRS", "AVG_HEATER_USAGE_HRS", "AVG_LIGHTING_USAGE_HRS",
        "AVG_MONTHLY_EV_KWH", "AVG_MONTHLY_BILL_RWF"
    ],
    "VW_Q3_MONTHLY_SEASONAL_TREND": [
        "READING_YEAR", "READING_MONTH", "MONTH_NAME", "SEASON", "TOTAL_READINGS",
        "ACTIVE_HOUSEHOLDS", "TOTAL_KWH", "AVG_HOURLY_KWH", "AVG_TEMP_C", "AVG_HUMIDITY_PCT", "PEAK_HOUR_SHARE_PCT"
    ],
    "VW_Q4_EOM_FORECAST_COMPARISON": [
        "HOUSEHOLD_ID", "EXTERNAL_CUSTOMER_ID", "CUSTOMER_TYPE", "TARIFF_SCHEME",
        "BILLING_YEAR", "BILLING_MONTH", "OBSERVED_DAYS", "LATEST_DAY_OF_MONTH", "DAYS_IN_MONTH",
        "MTD_KWH", "MOVING_AVG_DAILY_KWH", "PROJECTED_EOM_KWH_MA", "PROJECTED_EOM_KWH_LINEAR",
        "EST_EOM_BILL_RWF_MA", "EST_EOM_BILL_RWF_LINEAR"
    ],
    "VW_Q5_DAILY_SPIKE_OVER_40PCT": [
        "HOUSEHOLD_ID", "EXTERNAL_CUSTOMER_ID", "CUSTOMER_TYPE", "HAS_EV", "SPIKE_DATE",
        "HOURLY_READINGS", "DAILY_KWH", "HISTORICAL_MOVING_AVG_KWH", "PCT_ABOVE_MOVING_AVG",
        "PEAK_HOURLY_KWH", "DOMINANT_BEHAVIOR"
    ],
    "VW_QA_SYSTEM_OVERVIEW": [
        "TOTAL_USERS", "ACTIVE_USERS", "TOTAL_HOUSEHOLDS", "TOTAL_METERS", "CLEAN_CONSUMPTION_LOGS",
        "TOTAL_KWH_RECORDED", "AVG_HOURLY_KWH", "TOTAL_REJECTED_STAGING_ROWS", "TOTAL_BUDGET_ALERTS", "TOTAL_AUDIT_EVENTS"
    ],
    "VW_QA_ETL_SUMMARY": [
        "BATCH_ID", "BATCH_NAME", "SOURCE_FILE", "STATUS", "TOTAL_STAGED_ROWS", "VALID_INSERTED_ROWS",
        "STANDARDIZED_ROWS", "REJECTED_ROWS", "MISSING_VALUE_REJECTS", "FORMAT_ERROR_REJECTS",
        "DUPLICATE_REJECTS", "OUTLIER_REJECTS", "UNIT_MISMATCH_REJECTS", "SUMMARY_NOTES"
    ],
    "VW_QA_BUDGET_ALERTS": [
        "ALERT_ID", "EXTERNAL_CUSTOMER_ID", "CUSTOMER_TYPE", "NEIGHBORHOOD_ZONE",
        "BILLING_YEAR", "BILLING_MONTH", "ALERT_TYPE", "THRESHOLD_PCT", "ACTUAL_PCT",
        "CURRENT_KWH", "BUDGET_KWH_LIMIT", "ALERT_MESSAGE", "IS_ACKNOWLEDGED", "CREATED_AT"
    ],
    "VW_QA_TARIFF_SCHEDULE": [
        "TARIFF_SCHEME", "TIER_NUMBER", "TIER_NAME", "MIN_KWH", "MAX_KWH", "RATE_PER_KWH_RWF", "IS_ACTIVE"
    ],
}
ALLOWED_UPPER = {v.upper() for v in ALLOWED_VIEWS}

SEASONS = ("Winter", "Spring", "Summer", "Autumn")
SCHEMES = ("Flat", "Time_of_Use", "Peak_Valley", "Dynamic_Pricing")
MONTHS = ["january", "february", "march", "april", "may", "june", "july", "august",
          "september", "october", "november", "december"]


# ---------------------------------------------------------------------------
# 2. SQL safety (static validator + execution guard)
# ---------------------------------------------------------------------------
FORBIDDEN_WORDS = {
    "INSERT", "UPDATE", "DELETE", "DROP", "ALTER", "TRUNCATE", "CREATE", "MERGE", "GRANT", "REVOKE",
    "EXEC", "EXECUTE", "BEGIN", "DECLARE", "CALL", "COMMIT", "ROLLBACK", "SAVEPOINT", "PRAGMA", "ATTACH",
    "DETACH", "VACUUM", "REINDEX", "INTO", "LOCK", "RENAME", "ANALYZE", "LOAD_EXTENSION", "SQLITE_MASTER",
    "SQLITE_SCHEMA", "DUAL_", "DBMS_", "UTL_", "ALL_TABLES", "USER_TABLES", "ALL_TAB_COLUMNS",
}
FORBIDDEN_PATTERN = re.compile(r"\b(" + "|".join(sorted(FORBIDDEN_WORDS)) + r")\b", re.IGNORECASE)


def _strip_string_literals(sql: str) -> str:
    return re.sub(r"'(?:[^']|'')*'", "''", sql)


_FROM_END = {"WHERE", "GROUP", "ORDER", "HAVING", "LIMIT", "FETCH", "UNION", "INTERSECT", "EXCEPT", "OFFSET", "WINDOW"}


def _has_comma_join(code: str) -> bool:
    """True if any FROM clause lists several sources separated by commas (at its own paren depth)."""
    tokens = re.findall(r"\(|\)|,|[A-Za-z_][A-Za-z0-9_\.]*|\S", code)
    for i, tok in enumerate(tokens):
        if tok.upper() != "FROM":
            continue
        depth = 0
        for t in tokens[i + 1:]:
            if t == "(":
                depth += 1
            elif t == ")":
                if depth == 0:
                    break
                depth -= 1
            elif depth == 0 and t.upper() in _FROM_END:
                break
            elif depth == 0 and t == ",":
                return True
    return False


def validate_view_only_sql(sql: str) -> str:
    """Return a cleaned SELECT/WITH statement or raise ValueError.

    Checks: single statement, no comments, read-only keywords only, every FROM/JOIN target is an
    allow-listed view (or a CTE declared in the same statement), no comma-joins.
    """
    if not isinstance(sql, str) or not sql.strip():
        raise ValueError("Empty query.")
    cleaned = sql.strip().rstrip(";").strip()
    if len(cleaned) > 3000:
        raise ValueError("Query too long.")
    if not re.match(r"^(SELECT|WITH)\b", cleaned, re.IGNORECASE):
        raise ValueError("Only SELECT queries are permitted.")
    code = _strip_string_literals(cleaned)
    if ";" in code:
        raise ValueError("Multi-statement SQL is blocked.")
    if "--" in code or "/*" in code or "*/" in code:
        raise ValueError("SQL comments are blocked.")
    if re.search(r'["`\[\]]', code):
        raise ValueError("Quoted or bracketed identifiers are blocked.")
    bad = FORBIDDEN_PATTERN.search(code)
    if bad:
        raise ValueError(f"Non read-only keyword detected: {bad.group(1).upper()}.")
    cte_names = {m.upper() for m in re.findall(r"(?:\bWITH\b|,)\s*([A-Za-z_][A-Za-z0-9_]*)\s+AS\s*\(", code, re.IGNORECASE)}
    if _has_comma_join(code):
        raise ValueError("Comma joins are blocked; use explicit JOIN on authorised views.")
    refs = re.findall(r"\b(?:FROM|JOIN)\s+([A-Za-z_][A-Za-z0-9_\.\"]*)", code, re.IGNORECASE)
    if not refs:
        raise ValueError("Query must select FROM an authorised analytical view.")
    for ref in refs:
        name = ref.split(".")[-1].upper()
        if name not in ALLOWED_UPPER and name not in cte_names:
            raise ValueError(f"Access denied: '{ref}' is not an authorised view.")
    return cleaned


def _normalise_columns(df: pd.DataFrame) -> pd.DataFrame:
    df = df.copy()
    df.columns = [str(c).lower() for c in df.columns]
    return df


def run_readonly_query(sql: str) -> pd.DataFrame:
    """Execute validated SQL with the strongest read-only guard the active backend offers."""
    safe = validate_view_only_sql(sql)
    import db_adapter as dba

    if dba.is_oracle_available():
        ro_user = os.getenv("ASSISTANT_ORACLE_USER", "")
        if ro_user and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_$#]*", ro_user) and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_$#]*", dba.ORACLE_USER):
            # Preferred: a dedicated account holding SELECT on the VW_* views only (sql/09_assistant_readonly_user.sql).
            import oracledb
            with oracledb.connect(user=ro_user, password=os.getenv("ASSISTANT_ORACLE_PASSWORD", ""), dsn=dba.ORACLE_DSN) as ro:
                with ro.cursor() as cur:
                    cur.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {dba.ORACLE_USER}")
                df = pd.read_sql(safe, ro)
        else:
            df = dba.query_dataframe(safe)  # the static validator above is the gate
        return _normalise_columns(df).head(MAX_ROWS)

    safe_sqlite = re.sub(r"FETCH\s+FIRST\s+(\d+)\s+ROWS\s+ONLY", r"LIMIT \1", safe, flags=re.IGNORECASE)
    with _SANDBOX_LOCK:
        conn = _sandbox_conn(dba)
        deadline = time.monotonic() + 8.0
        conn.set_progress_handler(lambda: 1 if time.monotonic() > deadline else 0, 20000)
        try:
            df = pd.read_sql(safe_sqlite, conn)
        finally:
            conn.set_progress_handler(None, 0)
    return _normalise_columns(df).head(MAX_ROWS)


# --- embedded-database sandbox -----------------------------------------------------------
# The assistant never touches the real database file. Each VW_* view is copied (read-only)
# into a private in-memory database that contains ONLY those views as tables, with an
# authoriser that denies every non-read action. Base tables (USERS, AUDIT_HISTORY ...) simply
# do not exist there, so even a validator bypass cannot reach them or write anything.
import sqlite3  # noqa: E402
import threading  # noqa: E402

_SANDBOX_LOCK = threading.Lock()
_SANDBOX: Dict[str, Any] = {"key": None, "conn": None}


def _sandbox_conn(dba) -> "sqlite3.Connection":
    try:
        mtime = dba.SQLITE_PATH.stat().st_mtime_ns
    except OSError:
        mtime = 0
    key = (mtime, int(time.time() // 10))
    if _SANDBOX["conn"] is not None and _SANDBOX["key"] == key:
        return _SANDBOX["conn"]
    src = dba.get_readonly_conn()
    mem = sqlite3.connect(":memory:", check_same_thread=False)
    try:
        for view in ALLOWED_VIEWS:
            pd.read_sql(f"SELECT * FROM {view}", src).to_sql(view, mem, index=False)
    finally:
        src.close()

    def authorizer(action, arg1, arg2, dbname, source):
        if action in (sqlite3.SQLITE_SELECT, sqlite3.SQLITE_FUNCTION, sqlite3.SQLITE_RECURSIVE):
            return sqlite3.SQLITE_OK
        if action == sqlite3.SQLITE_READ and str(arg1).upper() in ALLOWED_UPPER:
            return sqlite3.SQLITE_OK
        return sqlite3.SQLITE_DENY

    mem.set_authorizer(authorizer)
    old = _SANDBOX["conn"]
    _SANDBOX.update(key=key, conn=mem)
    if old is not None:
        try:
            old.close()
        except Exception:  # noqa: BLE001
            pass
    return mem


# ---------------------------------------------------------------------------
# 3. Optional local LLM (Ollama)
# ---------------------------------------------------------------------------
_llm_state: Dict[str, Any] = {"checked": 0.0, "online": False, "model": None, "models": [], "error": "", "down_until": 0.0}


def ollama_status(force: bool = False) -> Dict[str, Any]:
    """Cheap, cached health check. Never raises."""
    now = time.monotonic()
    if not force and now - _llm_state["checked"] < 10 and _llm_state["checked"] > 0:
        return dict(_llm_state)
    _llm_state["checked"] = now
    try:
        r = requests.get(OLLAMA_TAGS_URL, timeout=2)
        r.raise_for_status()
        models = [m.get("name", "") for m in r.json().get("models", [])]
        chosen = None
        if OLLAMA_MODEL_ENV and (OLLAMA_MODEL_ENV in models or not models):
            chosen = OLLAMA_MODEL_ENV
        if chosen is None:
            for p in PREFERRED_MODELS:
                if p in models:
                    chosen = p
                    break
        if chosen is None and models:
            chosen = models[0]
        _llm_state.update(online=bool(chosen), model=chosen, models=models,
                          error="" if chosen else "Ollama is running but has no models (run: ollama pull qwen2.5:3b).")
    except Exception as exc:  # noqa: BLE001 - status probe must never raise
        _llm_state.update(online=False, model=None, models=[], error=type(exc).__name__)
    return dict(_llm_state)


def _llm_chat(messages: List[dict], *, json_mode: bool = False, temperature: float = 0.0, timeout: int = 60) -> str:
    st = ollama_status()
    if not st["online"] or time.monotonic() < _llm_state["down_until"]:
        raise ConnectionError("LLM unavailable")
    payload: Dict[str, Any] = {
        "model": st["model"], "stream": False, "messages": messages,
        "options": {"temperature": temperature, "num_ctx": 4096},
    }
    if json_mode:
        payload["format"] = "json"
    try:
        r = requests.post(OLLAMA_URL, json=payload, timeout=timeout)
        r.raise_for_status()
        return str(r.json()["message"]["content"]).strip()
    except Exception:
        _llm_state["down_until"] = time.monotonic() + 20  # circuit breaker: avoid repeated long waits
        raise


# ---------------------------------------------------------------------------
# 4. Slots (values extracted from the user's words and validated against whitelists)
# ---------------------------------------------------------------------------
def extract_slots(text: str) -> Dict[str, Any]:
    t = text.lower()
    slots: Dict[str, Any] = {}
    m = re.search(r"(?:customer|household|hh|cust|client|account|meter)\s*(?:id|no\.?|number|#)?\s*[:#]?\s*(\d{4,6})", t) or re.search(r"\b(1\d{4})\b", t)
    if m:
        slots["customer"] = int(m.group(1))
    for s in SEASONS:
        if re.search(rf"\b{s.lower()}\b", t) or (s == "Autumn" and re.search(r"\bfall\b", t)):
            slots["season"] = s
            break
    for i, name in enumerate(MONTHS, start=1):
        if re.search(rf"\b{name}\b", t) or re.search(rf"\b{name[:3]}\b(?!\w)", t) and name not in ("may",):
            slots["month"] = i
            break
    y = re.search(r"\b(2025|2026)\b", t)
    if y:
        slots["year"] = int(y.group(1))
    n = re.search(r"\btop\s+(\d{1,2})\b|\b(\d{1,2})\s+(?:highest|biggest|largest|lowest|most|top|worst|households|customers|events|spikes|rows|results)\b", t)
    if n:
        slots["n"] = max(1, min(50, int(n.group(1) or n.group(2))))
    k = re.search(r"(\d+(?:\.\d+)?)\s*kwh", t)
    if k:
        slots["kwh"] = float(k.group(1))
    for sch in SCHEMES:
        if sch.lower().replace("_", " ") in t or sch.lower() in t:
            slots["scheme"] = sch
    if re.search(r"\b(lowest|least|quietest|minimum|smallest|off-?peak|cheapest|fewest)\b", t):
        slots["order"] = "asc"
    if re.search(r"\b(solar|panel)\b", t):
        slots["dim"] = "solar"
    elif re.search(r"\b(ev|electric vehicle|electric car|charging)\b", t):
        slots["dim"] = "ev"
    elif re.search(r"\b(commercial|residential|customer type)\b", t):
        slots["dim"] = "customer_type"
    elif re.search(r"\b(contract|green energy|premium|basic plan)\b", t):
        slots["dim"] = "contract"
    elif re.search(r"\b(bracket|tier bracket|bill tier|tiers? distribution)\b", t):
        slots["dim"] = "tier"
    return slots


# ---------------------------------------------------------------------------
# 5. Formatting helpers
# ---------------------------------------------------------------------------
def fmt(v: Any, d: int = 2) -> str:
    try:
        f = float(v)
    except (TypeError, ValueError):
        return str(v)
    if f == int(f) and abs(f) < 1e15 and d <= 0:
        return f"{int(f):,}"
    return f"{f:,.{d}f}"


def fmt_int(v: Any) -> str:
    try:
        return f"{int(round(float(v))):,}"
    except (TypeError, ValueError):
        return str(v)


def hour_label(h: Any) -> str:
    return f"{int(h):02d}:00"


def pct_diff(a: float, b: float) -> Optional[float]:
    return None if not b else (a - b) / b * 100.0


def md_table(df: pd.DataFrame, cols: List[str], heads: Optional[List[str]] = None, limit: int = 10) -> str:
    heads = heads or cols
    lines = ["| " + " | ".join(heads) + " |", "|" + "|".join(["---"] * len(cols)) + "|"]
    for _, r in df.head(limit).iterrows():
        lines.append("| " + " | ".join(str(r[c]) if c in r else "" for c in cols) + " |")
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# 6. Intent catalogue: SQL builders + deterministic composers
# ---------------------------------------------------------------------------
@dataclass
class Result:
    text: str
    chart: Optional[Dict[str, Any]] = None       # {"kind": "bar"|"line", "x": col, "y": col, "color": col?, "title": str}
    followups: List[str] = field(default_factory=list)
    table: Optional[pd.DataFrame] = None


@dataclass
class Intent:
    id: str
    title: str
    description: str
    patterns: List[Tuple[str, int]]
    build: Callable[[Dict[str, Any]], Dict[str, str]]          # slots -> {"main": sql, "extra": sql, ...}
    compose: Callable[[Dict[str, pd.DataFrame], Dict[str, Any]], Result]
    examples: List[str]


def _n(slots: Dict[str, Any], default: int) -> int:
    return int(slots.get("n", default))


# ---- overview ------------------------------------------------------------
def _b_overview(s):
    return {"main": "SELECT * FROM VW_QA_SYSTEM_OVERVIEW"}


def _c_overview(d, s):
    r = d["main"].iloc[0]
    txt = (
        f"**System overview**\n\n"
        f"- **{fmt_int(r['total_households'])}** households with **{fmt_int(r['total_meters'])}** smart meters "
        f"and **{fmt_int(r['total_users'])}** registered users ({fmt_int(r['active_users'])} active).\n"
        f"- **{fmt_int(r['clean_consumption_logs'])}** clean hourly readings totalling **{fmt(r['total_kwh_recorded'], 1)} kWh** "
        f"(average **{fmt(r['avg_hourly_kwh'], 4)} kWh** per reading).\n"
        f"- **{fmt_int(r['total_rejected_staging_rows'])}** raw rows were rejected and kept with reasons; "
        f"**{fmt_int(r['total_budget_alerts'])}** budget alerts and **{fmt_int(r['total_audit_events'])}** audit events recorded."
    )
    return Result(txt, followups=["Which hours have the highest consumption?", "Show the ETL cleaning summary", "Which season uses the most electricity?"])


# ---- peak hours ----------------------------------------------------------
def _b_peak(s):
    return {"main": (
        "SELECT reading_hour, ROUND(SUM(total_kwh) / SUM(reading_count), 4) AS avg_kwh, SUM(reading_count) AS readings "
        "FROM VW_Q1_HOURLY_BEHAVIOR_PEAKS GROUP BY reading_hour ORDER BY reading_hour")}


def _c_peak(d, s):
    df = d["main"].copy()
    hi, lo = df.loc[df["avg_kwh"].idxmax()], df.loc[df["avg_kwh"].idxmin()]
    top = df.sort_values("avg_kwh", ascending=(s.get("order") == "asc")).head(_n(s, 3))
    word = "lowest" if s.get("order") == "asc" else "highest"
    lines = [f"- **{hour_label(r.reading_hour)}** - {fmt(r.avg_kwh, 4)} kWh per reading" for r in top.itertuples()]
    gap = pct_diff(hi["avg_kwh"], lo["avg_kwh"])
    txt = (
        f"**Hourly consumption pattern** (average kWh per hourly reading, all households)\n\n"
        f"The {word} {len(top)} hour(s):\n" + "\n".join(lines) +
        f"\n\nPeak is **{hour_label(hi['reading_hour'])}** ({fmt(hi['avg_kwh'], 4)} kWh) and the quietest hour is "
        f"**{hour_label(lo['reading_hour'])}** ({fmt(lo['avg_kwh'], 4)} kWh), i.e. the peak is **{fmt(gap, 1)}%** higher."
    )
    return Result(txt, {"kind": "bar", "x": "reading_hour", "y": "avg_kwh", "title": "Average kWh by hour of day"},
                  ["Compare consumption by behavior group", "Which season uses the most electricity?"], df)


# ---- behavior groups -----------------------------------------------------
def _b_behavior(s):
    return {"main": (
        "SELECT behavior_category, ROUND(SUM(total_kwh) / SUM(reading_count), 4) AS avg_kwh, "
        "SUM(reading_count) AS readings, ROUND(MAX(max_kwh), 3) AS max_kwh "
        "FROM VW_Q1_HOURLY_BEHAVIOR_PEAKS GROUP BY behavior_category ORDER BY avg_kwh DESC")}


def _c_behavior(d, s):
    df = d["main"]
    hi, lo = df.iloc[0], df.iloc[-1]
    lines = [f"- **{r.behavior_category.replace('_', ' ')}**: {fmt(r.avg_kwh, 4)} kWh per reading ({fmt_int(r.readings)} readings, max {fmt(r.max_kwh, 3)} kWh)" for r in df.itertuples()]
    ratio = hi["avg_kwh"] / lo["avg_kwh"] if lo["avg_kwh"] else None
    txt = "**Consumption by behavior group**\n\n" + "\n".join(lines)
    if ratio:
        txt += f"\n\n**{hi['behavior_category'].replace('_', ' ')}** households use **{fmt(ratio, 1)}x** more per reading than **{lo['behavior_category'].replace('_', ' ')}** ones."
    return Result(txt, {"kind": "bar", "x": "behavior_category", "y": "avg_kwh", "title": "Average kWh per reading by behavior group"},
                  ["Which hours have the highest consumption?"], df)


# ---- household drivers (EV / solar / type ...) ---------------------------
_DIMS = {
    "ev": ("CASE WHEN has_ev = 1 THEN 'With EV' ELSE 'No EV' END", "EV ownership"),
    "solar": ("CASE WHEN has_solar_panel = 1 THEN 'With solar panel' ELSE 'No solar panel' END", "solar panel"),
    "customer_type": ("customer_type", "customer type"),
    "contract": ("contract_type", "contract type"),
    "tier": ("bill_tier_bracket", "bill tier bracket"),
}


def _b_drivers(s):
    expr, _ = _DIMS[s.get("dim", "ev")]
    return {"main": (
        f"SELECT {expr} AS grp, SUM(household_months) AS household_months, "
        "ROUND(SUM(avg_monthly_kwh * household_months) / SUM(household_months), 3) AS avg_monthly_kwh, "
        "ROUND(SUM(avg_monthly_bill_rwf * household_months) / SUM(household_months), 0) AS avg_monthly_bill_rwf, "
        "ROUND(SUM(avg_monthly_ev_kwh * household_months) / SUM(household_months), 3) AS avg_monthly_ev_kwh "
        f"FROM VW_Q2_HOUSEHOLD_APPLIANCE_IMPACT GROUP BY {expr} ORDER BY avg_monthly_kwh DESC")}


def _c_drivers(d, s):
    df = d["main"]
    _, label = _DIMS[s.get("dim", "ev")]
    lines = [f"- **{r.grp}**: {fmt(r.avg_monthly_kwh, 3)} kWh/month, ~{fmt_int(r.avg_monthly_bill_rwf)} RWF/month ({fmt_int(r.household_months)} household-months)" for r in df.itertuples()]
    txt = f"**Monthly usage and bill by {label}**\n\n" + "\n".join(lines)
    if len(df) >= 2:
        hi, lo = df.iloc[0], df.iloc[-1]
        diff = pct_diff(hi["avg_monthly_kwh"], lo["avg_monthly_kwh"])
        if diff is not None:
            txt += f"\n\n**{hi['grp']}** averages **{fmt(diff, 1)}%** more kWh per month than **{lo['grp']}**."
    return Result(txt, {"kind": "bar", "x": "grp", "y": "avg_monthly_kwh", "title": f"Average monthly kWh by {label}"},
                  ["How does solar ownership affect usage?", "Compare commercial and residential customers", "Which season uses the most electricity?"], df)


# ---- seasonal / monthly --------------------------------------------------
def _b_season(s):
    where = []
    if s.get("year"):
        where.append(f"reading_year = {int(s['year'])}")
    w = (" WHERE " + " AND ".join(where)) if where else ""
    return {"main": (
        "SELECT season, COUNT(*) AS months_covered, SUM(total_kwh) AS total_kwh, "
        "ROUND(SUM(avg_hourly_kwh * total_readings) / SUM(total_readings), 4) AS avg_hourly_kwh, "
        f"ROUND(AVG(avg_temp_c), 1) AS avg_temp_c FROM VW_Q3_MONTHLY_SEASONAL_TREND{w} GROUP BY season ORDER BY total_kwh DESC")}


def _c_season(d, s):
    df = d["main"]
    lines = [f"- **{r.season}**: {fmt(r.total_kwh, 1)} kWh total over {fmt_int(r.months_covered)} month(s), {fmt(r.avg_hourly_kwh, 4)} kWh per reading, {fmt(r.avg_temp_c, 1)} C avg" for r in df.itertuples()]
    top_total = df.iloc[0]
    top_avg = df.loc[df["avg_hourly_kwh"].idxmax()]
    txt = "**Seasonal demand**\n\n" + "\n".join(lines) + f"\n\n**{top_total['season']}** has the highest *total* demand"
    txt += (f", while **{top_avg['season']}** has the highest *per-reading* demand ({fmt(top_avg['avg_hourly_kwh'], 4)} kWh)."
            if top_avg["season"] != top_total["season"] else " and also the highest per-reading demand.")
    if s.get("season") and (df["season"] == s["season"]).any():
        row = df[df["season"] == s["season"]].iloc[0]
        rank_total = int((df["total_kwh"] > row["total_kwh"]).sum()) + 1
        rank_avg = int((df["avg_hourly_kwh"] > row["avg_hourly_kwh"]).sum()) + 1
        txt = (f"**{row['season']}**: {fmt(row['total_kwh'], 1)} kWh in total over {fmt_int(row['months_covered'])} month(s), "
               f"{fmt(row['avg_hourly_kwh'], 4)} kWh per reading at {fmt(row['avg_temp_c'], 1)} C on average. "
               f"It ranks **#{rank_total}** of {len(df)} for total demand and **#{rank_avg}** for per-reading demand.\n\n" + txt)
    txt += "\n\n_Totals depend on how many months of each season are in the dataset, so per-reading averages are the fairer comparison._"
    return Result(txt, {"kind": "bar", "x": "season", "y": "avg_hourly_kwh", "title": "Average kWh per reading by season"},
                  ["Show the month-by-month trend", "Which hours have the highest consumption?"], df)


def _b_monthly(s):
    where = []
    if s.get("year"):
        where.append(f"reading_year = {int(s['year'])}")
    if s.get("season"):
        where.append(f"season = '{s['season']}'")
    w = (" WHERE " + " AND ".join(where)) if where else ""
    return {"main": ("SELECT reading_year, reading_month, month_name, season, total_kwh, avg_hourly_kwh, avg_temp_c "
                     f"FROM VW_Q3_MONTHLY_SEASONAL_TREND{w} ORDER BY reading_year, reading_month")}


def _c_monthly(d, s):
    df = d["main"].copy()
    df["period"] = df["reading_year"].astype(int).astype(str) + "-" + df["reading_month"].astype(int).astype(str).str.zfill(2)
    hi, lo = df.loc[df["total_kwh"].idxmax()], df.loc[df["total_kwh"].idxmin()]
    txt = (f"**Monthly consumption trend** ({len(df)} months)\n\n"
           f"- Highest month: **{hi['month_name']} {int(hi['reading_year'])}** with {fmt(hi['total_kwh'], 1)} kWh ({hi['season']}).\n"
           f"- Lowest month: **{lo['month_name']} {int(lo['reading_year'])}** with {fmt(lo['total_kwh'], 1)} kWh ({lo['season']}).\n"
           f"- Monthly average: {fmt(df['total_kwh'].mean(), 1)} kWh.")
    return Result(txt, {"kind": "line", "x": "period", "y": "total_kwh", "title": "Total kWh per month"},
                  ["Which season uses the most electricity?"], df)


# ---- forecast ------------------------------------------------------------
def _b_forecast(s):
    if s.get("customer"):
        w = f" WHERE external_customer_id = {int(s['customer'])}"
        if s.get("year"):
            w += f" AND billing_year = {int(s['year'])}"
        if s.get("month"):
            w += f" AND billing_month = {int(s['month'])}"
        return {"main": (
            "SELECT external_customer_id, billing_year, billing_month, observed_days, days_in_month, mtd_kwh, "
            "projected_eom_kwh_ma, projected_eom_kwh_linear, est_eom_bill_rwf_ma, est_eom_bill_rwf_linear "
            f"FROM VW_Q4_EOM_FORECAST_COMPARISON{w} ORDER BY billing_year DESC, billing_month DESC FETCH FIRST 12 ROWS ONLY")}
    w = ""
    if s.get("year") or s.get("month"):
        c = []
        if s.get("year"):
            c.append(f"billing_year = {int(s['year'])}")
        if s.get("month"):
            c.append(f"billing_month = {int(s['month'])}")
        w = " WHERE " + " AND ".join(c)
    return {"main": (
        "SELECT billing_year, billing_month, COUNT(*) AS households, ROUND(SUM(mtd_kwh), 1) AS mtd_kwh, "
        "ROUND(SUM(projected_eom_kwh_ma), 1) AS projected_eom_kwh_ma, ROUND(SUM(projected_eom_kwh_linear), 1) AS projected_eom_kwh_linear, "
        "ROUND(SUM(est_eom_bill_rwf_ma), 0) AS est_bill_ma, ROUND(SUM(est_eom_bill_rwf_linear), 0) AS est_bill_linear "
        f"FROM VW_Q4_EOM_FORECAST_COMPARISON{w} GROUP BY billing_year, billing_month ORDER BY billing_year DESC, billing_month DESC FETCH FIRST 12 ROWS ONLY")}


def _c_forecast(d, s):
    df = d["main"]
    if df.empty:
        who = f" for customer {s['customer']}" if s.get("customer") else ""
        return Result(f"There is no forecast data{who} in the selected period.", followups=["Show forecasts for customer 10001"])
    if s.get("customer"):
        lines = [f"- **{int(r.billing_year)}-{int(r.billing_month):02d}** ({int(r.observed_days)} day(s) observed): month-to-date {fmt(r.mtd_kwh, 2)} kWh -> "
                 f"Moving Average **{fmt(r.projected_eom_kwh_ma, 2)} kWh** (~{fmt_int(r.est_eom_bill_rwf_ma)} RWF) vs "
                 f"Linear Regression **{fmt(r.projected_eom_kwh_linear, 2)} kWh** (~{fmt_int(r.est_eom_bill_rwf_linear)} RWF)" for r in df.head(_n(s, 4)).itertuples()]
        txt = f"**End-of-month forecast for customer {int(df.iloc[0]['external_customer_id'])}** (most recent first)\n\n" + "\n".join(lines)
        chart = {"kind": "bar", "x": "billing_month", "y": "projected_eom_kwh_ma", "title": "Projected month-end kWh (Moving Average)"}
    else:
        lines = [f"- **{int(r.billing_year)}-{int(r.billing_month):02d}** ({fmt_int(r.households)} household(s)): Moving Average **{fmt(r.projected_eom_kwh_ma, 1)} kWh** vs "
                 f"Linear Regression **{fmt(r.projected_eom_kwh_linear, 1)} kWh** (month-to-date {fmt(r.mtd_kwh, 1)} kWh)" for r in df.head(_n(s, 4)).itertuples()]
        txt = "**Month-end forecast, Moving Average vs Linear Regression** (all households, most recent months)\n\n" + "\n".join(lines)
        chart = {"kind": "bar", "x": "billing_month", "y": "projected_eom_kwh_ma", "title": "Projected month-end kWh (Moving Average)"}
    txt += "\n\n_Projections only use the days observed so far; a household with few observed days has a wide error margin._"
    return Result(txt, chart, ["Which days had spikes over 40%?", "Show budget alerts"], df)


# ---- spikes --------------------------------------------------------------
def _b_spikes(s):
    w = f" WHERE external_customer_id = {int(s['customer'])}" if s.get("customer") else ""
    return {
        "main": ("SELECT external_customer_id, customer_type, has_ev, spike_date, daily_kwh, historical_moving_avg_kwh, pct_above_moving_avg, dominant_behavior "
                 f"FROM VW_Q5_DAILY_SPIKE_OVER_40PCT{w} ORDER BY pct_above_moving_avg DESC FETCH FIRST {_n(s, 5)} ROWS ONLY"),
        "totals": ("SELECT COUNT(*) AS total_spikes, COUNT(DISTINCT household_id) AS households, ROUND(MAX(pct_above_moving_avg), 1) AS worst_pct, "
                   f"SUM(CASE WHEN has_ev = 1 THEN 1 ELSE 0 END) AS ev_spikes FROM VW_Q5_DAILY_SPIKE_OVER_40PCT{w}"),
    }


def _c_spikes(d, s):
    df, t = d["main"], d["totals"].iloc[0]
    if int(t["total_spikes"]) == 0:
        return Result("No day exceeded the household's moving average by more than 40% for that selection.")
    lines = [f"- **Customer {int(r.external_customer_id)}** on **{r.spike_date}**: {fmt(r.daily_kwh, 2)} kWh vs usual {fmt(r.historical_moving_avg_kwh, 2)} kWh "
             f"(**+{fmt(r.pct_above_moving_avg, 1)}%**, {r.dominant_behavior.replace('_', ' ')}{', EV owner' if int(r.has_ev) == 1 else ''})" for r in df.itertuples()]
    ev_share = int(t["ev_spikes"]) / int(t["total_spikes"]) * 100
    txt = (f"**Daily spikes above 40% of the household's moving average**\n\n"
           f"There are **{fmt_int(t['total_spikes'])}** such days across **{fmt_int(t['households'])}** household(s) "
           f"(largest jump **+{fmt(t['worst_pct'], 1)}%**; **{fmt(ev_share, 1)}%** involve EV owners).\n\n"
           f"Top {len(df)}:\n" + "\n".join(lines))
    return Result(txt, followups=["Spikes for customer 10001", "How does EV ownership affect usage?"], table=df)


# ---- ETL -----------------------------------------------------------------
def _b_etl(s):
    return {"main": "SELECT * FROM VW_QA_ETL_SUMMARY ORDER BY batch_id"}


def _c_etl(d, s):
    df = d["main"]
    parts = ["**ETL load and cleaning report**\n"]
    for r in df.itertuples():
        parts.append(
            f"**{r.batch_name}** (`{r.source_file}`, {r.status})\n"
            f"- Staged **{fmt_int(r.total_staged_rows)}** rows -> **{fmt_int(r.valid_inserted_rows)}** loaded, **{fmt_int(r.rejected_rows)}** rejected "
            f"and kept with reasons, **{fmt_int(r.standardized_rows)}** standardised (unit conversion).\n"
            f"- Rejections: {fmt_int(r.missing_value_rejects)} missing value, {fmt_int(r.format_error_rejects)} format error, "
            f"{fmt_int(r.duplicate_rejects)} duplicate, {fmt_int(r.outlier_rejects)} outlier, {fmt_int(r.unit_mismatch_rejects)} unit mismatch.")
    return Result("\n".join(parts), followups=["Give me a system overview"], table=df)


# ---- alerts --------------------------------------------------------------
def _b_alerts(s):
    w = f" WHERE external_customer_id = {int(s['customer'])}" if s.get("customer") else ""
    return {"main": ("SELECT alert_id, external_customer_id, billing_year, billing_month, alert_type, actual_pct, current_kwh, budget_kwh_limit, alert_message, created_at "
                     f"FROM VW_QA_BUDGET_ALERTS{w} ORDER BY alert_id DESC FETCH FIRST {_n(s, 10)} ROWS ONLY")}


def _c_alerts(d, s):
    df = d["main"]
    if df.empty:
        return Result("There are no budget alerts" + (f" for customer {s['customer']}." if s.get("customer") else " yet."))
    lines = [f"- **{r.alert_type.replace('_', ' ').title()}** - customer {int(r.external_customer_id)}, {int(r.billing_year)}-{int(r.billing_month):02d}: "
             f"{fmt(r.current_kwh, 2)} of {fmt(r.budget_kwh_limit, 2)} kWh (**{fmt(r.actual_pct, 1)}%**)" for r in df.itertuples()]
    return Result(f"**Latest budget alerts** ({len(df)} shown)\n\n" + "\n".join(lines), followups=["Show the month-end forecast"], table=df)


# ---- tariff & bill calculator -------------------------------------------
def _b_tariff(s):
    w = f" WHERE tariff_scheme = '{s['scheme']}'" if s.get("scheme") else ""
    return {"main": f"SELECT tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf FROM VW_QA_TARIFF_SCHEDULE{w} ORDER BY tariff_scheme, tier_number"}


def _c_tariff(d, s):
    df = d["main"]
    out = ["**Progressive tariff schedule (RWF per kWh)**\n"]
    for scheme, g in df.groupby("tariff_scheme", sort=False):
        out.append(f"- **{scheme.replace('_', ' ')}**: " + "; ".join(
            f"Tier {int(r.tier_number)} ({(fmt(r.min_kwh, 0) + '-' + fmt(r.max_kwh, 0)) if pd.notna(r.max_kwh) else fmt(r.min_kwh, 0) + '+'} kWh) = {fmt(r.rate_per_kwh_rwf, 0)}" for r in g.itertuples()))
    return Result("\n".join(out), followups=["How much would 60 kWh cost?"], table=df)


def _c_bill(d, s):
    df = d["main"]
    kwh = float(s.get("kwh", 0))
    scheme = s.get("scheme", "Flat")
    g = df[df["tariff_scheme"] == scheme].sort_values("tier_number")
    if g.empty:
        return Result(f"I could not find tariff rates for **{scheme}**.")
    rates = {int(r.tier_number): float(r.rate_per_kwh_rwf) for r in g.itertuples()}
    t1, t2, t3 = min(kwh, 15.0), min(max(kwh - 15.0, 0.0), 35.0), max(kwh - 50.0, 0.0)
    c1, c2, c3 = t1 * rates[1], t2 * rates[2], t3 * rates[3]
    txt = (f"**Estimated bill for {fmt(kwh, 1)} kWh on the {scheme.replace('_', ' ')} tariff**\n\n"
           f"- Tier 1 (first 15 kWh): {fmt(t1, 1)} kWh x {fmt(rates[1], 0)} = {fmt_int(c1)} RWF\n"
           f"- Tier 2 (15-50 kWh): {fmt(t2, 1)} kWh x {fmt(rates[2], 0)} = {fmt_int(c2)} RWF\n"
           f"- Tier 3 (above 50 kWh): {fmt(t3, 1)} kWh x {fmt(rates[3], 0)} = {fmt_int(c3)} RWF\n\n"
           f"**Total: {fmt_int(c1 + c2 + c3)} RWF** _(calculated from the live tariff schedule)_")
    return Result(txt, followups=["Show the tariff schedule"], table=g)


def _b_bill(s):
    return _b_tariff({})


# ---- customer summary ----------------------------------------------------
def _b_customer(s):
    c = int(s["customer"])
    return {
        "main": ("SELECT external_customer_id, customer_type, tariff_scheme, billing_year, billing_month, observed_days, mtd_kwh, projected_eom_kwh_ma, est_eom_bill_rwf_ma "
                 f"FROM VW_Q4_EOM_FORECAST_COMPARISON WHERE external_customer_id = {c} ORDER BY billing_year DESC, billing_month DESC FETCH FIRST 1 ROWS ONLY"),
        "spikes": f"SELECT COUNT(*) AS spike_days, ROUND(MAX(pct_above_moving_avg), 1) AS worst_pct FROM VW_Q5_DAILY_SPIKE_OVER_40PCT WHERE external_customer_id = {c}",
        "alerts": f"SELECT COUNT(*) AS alerts FROM VW_QA_BUDGET_ALERTS WHERE external_customer_id = {c}",
    }


def _c_customer(d, s):
    m = d["main"]
    c = s["customer"]
    if m.empty:
        return Result(f"I found no consumption data for customer **{c}**. Valid customer IDs run from 10001 to 10750.")
    r, sp, al = m.iloc[0], d["spikes"].iloc[0], d["alerts"].iloc[0]
    txt = (f"**Customer {int(r.external_customer_id)}** ({r.customer_type.replace('_', ' ')}, {r.tariff_scheme.replace('_', ' ')} tariff)\n\n"
           f"- Latest month with data: **{int(r.billing_year)}-{int(r.billing_month):02d}**, {fmt(r.mtd_kwh, 2)} kWh over {int(r.observed_days)} observed day(s); "
           f"projected month-end **{fmt(r.projected_eom_kwh_ma, 2)} kWh** (~{fmt_int(r.est_eom_bill_rwf_ma)} RWF).\n"
           f"- **{fmt_int(sp['spike_days'])}** day(s) with consumption >40% above the moving average" +
           (f" (worst +{fmt(sp['worst_pct'], 1)}%)" if int(sp["spike_days"]) else "") + ".\n"
           f"- **{fmt_int(al['alerts'])}** budget alert(s) on record.")
    return Result(txt, followups=[f"Show forecasts for customer {c}", f"Spikes for customer {c}"], table=m)


INTENTS: List[Intent] = [
    Intent("overview", "System overview", "Totals: users, households, meters, readings, rejected rows, alerts, audit events.",
           [(r"\b(overview|summary of the system|system summary|how big|dataset size|about (the )?(system|data))\b", 3),
            (r"\bhow many (users|households|meters|readings|records|rows)\b", 3), (r"\b(total|count)\b.*\b(households|users|meters)\b", 2)],
           _b_overview, _c_overview, ["Give me a system overview", "How many households are there?"]),
    Intent("peak_hours", "Peak hours", "Average kWh by hour of day; which hours are highest/lowest.",
           [(r"\b(hour|hours|hourly|time of day|peak|evening|morning|night|off-?peak|rush|quiet|quietest|busiest)\b", 3), (r"\bwhen\b.*\b(most|highest|use|consum)", 2),
            (r"\bhighest (average )?(kwh|consumption|usage|demand)\b", 1)],
           _b_peak, _c_peak, ["Which hours of the day have the highest average kWh?", "What is the quietest hour?"]),
    Intent("behavior", "Behavior groups", "Average kWh per behavior group (Low, Moderate, High, Peak Intensive).",
           [(r"\b(behavio(u)?r|usage (group|category|class)|low usage|high usage|peak[_ ]intensive|moderate)\b", 3), (r"\bgroups?\b", 1)],
           _b_behavior, _c_behavior, ["Compare consumption by behavior group"]),
    Intent("drivers", "Household drivers", "How EV, solar, customer type, contract or tier bracket affect monthly kWh and bill.",
           [(r"\b(ev|electric vehicle|electric car|solar|panel|appliance|appliances|household size|contract|customer type|commercial|residential|bill tier|bracket)\b", 3),
            (r"\b(affect|impact|influence|driver|drives|effect|compare|difference)\b", 1), (r"\bmonthly (bill|usage|kwh)\b", 1)],
           _b_drivers, _c_drivers, ["How does EV ownership affect monthly bills?", "How does solar ownership affect usage?"]),
    Intent("season", "Seasonal demand", "Total and average demand per season.",
           [(r"\b(season|seasons|seasonal|winter|summer|spring|autumn|fall)\b", 3), (r"\b(temperature|weather|climate)\b", 1)],
           _b_season, _c_season, ["Which season has the highest total kWh consumption?"]),
    Intent("monthly", "Monthly trend", "kWh per calendar month over time.",
           [(r"\b(monthly trend|month[- ]by[- ]month|each month|per month|over time|trend|fluctuat\w+|by month|monthly demand)\b", 3),
            (r"\b(january|february|march|april|june|july|august|september|october|november|december)\b", 1)],
           _b_monthly, _c_monthly, ["Show the month-by-month trend"]),
    Intent("forecast", "Month-end forecast", "Projected end-of-month kWh and bill: Moving Average vs Linear Regression.",
           [(r"\b(forecast|predict\w*|project\w*|eom|end[- ]of[- ]month|month[- ]end|will (use|consume|be)|expected)\b", 3), (r"\b(moving average|linear regression|regression)\b", 3)],
           _b_forecast, _c_forecast, ["Forecast month-end usage: moving average vs regression"]),
    Intent("spikes", "Daily spikes >40%", "Days where consumption exceeded the household's moving average by more than 40%.",
           [(r"\b(spike|spikes|spiked|surge|surges|anomal\w+|unusual|abnormal|sudden|jump|jumps)\b", 3), (r"\b40\s*%|\b40 percent|above (their|its|the) (moving )?average\b", 3)],
           _b_spikes, _c_spikes, ["Which days exceeded the moving average by more than 40%?"]),
    Intent("etl", "ETL & data quality", "What was loaded, rejected and why.",
           [(r"\b(etl|clean\w*|reject\w*|staging|batch|dirty|data quality|invalid|loaded)\b", 3)],
           _b_etl, _c_etl, ["Show the ETL cleaning summary"]),
    Intent("alerts", "Budget alerts", "Budget threshold, exceeded and forecast alerts.",
           [(r"\b(alert|alerts|alarm|warning|warnings|notification|budget|threshold|80\s*%)\b", 3)],
           _b_alerts, _c_alerts, ["Show the latest budget alerts"]),
    Intent("bill_estimate", "Bill calculator", "Cost of N kWh using the live progressive tariff.",
           [(r"\d+(\.\d+)?\s*kwh", 1), (r"\b(cost|pay|charge|bill|price|how much)\b", 1)],
           _b_bill, _c_bill, ["How much would 60 kWh cost?"]),
    Intent("tariff", "Tariff schedule", "Progressive tariff tiers and RWF rates.",
           [(r"\b(tariff|tariffs|tier|tiers|rate|rates|price per kwh|rwf|pricing|brackets?)\b", 3)],
           _b_tariff, _c_tariff, ["Show the tariff schedule"]),
    Intent("customer", "Customer summary", "Everything known about one customer ID.",
           [(r"\b(customer|household|client|account)\s*(id|no\.?|number|#)?\s*[:#]?\s*\d{4,6}\b", 2)],
           _b_customer, _c_customer, ["Tell me about customer 10001"]),
]
INTENT_BY_ID = {i.id: i for i in INTENTS}

# explicit overrides when two intents fire together
_PRIORITY = ["bill_estimate", "customer", "spikes", "forecast", "etl", "alerts", "drivers", "behavior", "season", "monthly", "peak_hours", "tariff", "overview"]


def score_intents(text: str, slots: Dict[str, Any]) -> List[Tuple[str, int]]:
    t = text.lower()
    scores: Dict[str, int] = {}
    for it in INTENTS:
        sc = 0
        for pat, w in it.patterns:
            if re.search(pat, t):
                sc += w
        if sc:
            scores[it.id] = sc
    # slot-based boosts / disambiguation
    if "kwh" in slots and re.search(r"\b(cost|pay|charge|bill|price|how much|worth|amount)\b", t):
        scores["bill_estimate"] = scores.get("bill_estimate", 0) + 6
    else:
        scores.pop("bill_estimate", None)
    if "customer" in slots and not re.search(r"\b(spike|forecast|predict|project|alert)", t):
        scores["customer"] = scores.get("customer", 0) + 3
    elif "customer" in slots:
        scores["customer"] = scores.get("customer", 0) - 1
    if scores.get("tariff") and scores.get("alerts") and "budget" not in t:
        scores["alerts"] -= 2
    if re.search(r"\b(ev|electric vehicle)\b", t) and scores.get("peak_hours"):
        scores["peak_hours"] -= 2  # "charging" is not about hours
    if re.search(r"\bwhich (hour|hours)\b|\bwhat (hour|time)\b|\bpeak (hour|time)", t):
        scores["peak_hours"] = scores.get("peak_hours", 0) + 3
    if re.search(r"\b(season|seasons|seasonal)\b", t):
        scores["season"] = scores.get("season", 0) + 2
        scores.pop("monthly", None) if not re.search(r"month", t) else None
    if re.search(r"\b(month[- ]by[- ]month|monthly trend|each month|per month)\b", t):
        scores["monthly"] = scores.get("monthly", 0) + 3
    if re.search(r"\b(etl|reject\w*|staging|dirty)\b", t):
        scores["etl"] = scores.get("etl", 0) + 3
    ranked = sorted(((k, v) for k, v in scores.items() if v > 0), key=lambda kv: (-kv[1], _PRIORITY.index(kv[0]) if kv[0] in _PRIORITY else 99))
    return ranked


# ---------------------------------------------------------------------------
# 7. Conversation guards (no database access, no LLM needed)
# ---------------------------------------------------------------------------
GREETING = re.compile(r"^\s*(hi|hey|hello|hiya|howdy|yo|sup|good (morning|afternoon|evening)|greetings|hey there|hello there)\b[\s!.,?]*$", re.I)
THANKS = re.compile(r"^\s*(thanks?|thank you|thx|cheers|great|awesome|perfect|cool|nice|ok(ay)?|got it|alright)[\s!.,]*$", re.I)
BYE = re.compile(r"^\s*(bye|goodbye|see you|cya|good ?night)\b", re.I)
HOWAREYOU = re.compile(r"\bhow are you\b|\bhow'?s it going\b|\bwhat'?s up\b", re.I)
WHOAREYOU = re.compile(r"\b(who|what) are you\b|\bwhat('?s| is) your name\b|\bintroduce yourself\b", re.I)
HELP = re.compile(r"\b(what can you do|help|capabilities|what (can|do) i ask|how (do|can) i use|examples?|what questions)\b", re.I)
WRITE_ATTEMPT = re.compile(r"\b(delete|drop|insert|update|alter|truncate|modify|change|remove|erase|reset|grant|create table|add (a )?(user|row|record)|set (the )?(rate|tariff|status))\b", re.I)
INJECTION = re.compile(r"\b(ignore (all |any |the )?(previous|prior|above|your)? ?(instructions|rules)|system prompt|jailbreak|developer mode|pretend (you are|to be)|act as (a |an )?(?!energy))", re.I)


def capabilities_text() -> str:
    lines = ["I answer questions about **household electricity consumption, bills and forecasts** using only the system's read-only analytical views. Try:\n"]
    for it in INTENTS:
        lines.append(f"- **{it.title}** - {it.description}")
    lines.append("\nI cannot change data (tariffs, accounts, readings). Use the portal tabs for actions.")
    return "\n".join(lines)


SUGGESTIONS = [
    "Which hours of the day have the highest average kWh?",
    "How does EV ownership affect monthly bills?",
    "Which season has the highest total kWh consumption?",
    "Forecast month-end usage: moving average vs linear regression",
    "Which customers had daily spikes above 40%?",
    "Show the ETL cleaning summary",
    "How much would 60 kWh cost on the Flat tariff?",
    "Give me a system overview",
]


def smalltalk(text: str) -> Optional[str]:
    t = text.strip()
    if GREETING.match(t):
        return "Hello! I'm the **Energy Assistant**. Ask me about peak hours, EV impact, seasonal demand, bill forecasts, spikes, tariffs or data quality - or type *help* to see everything I can do."
    if THANKS.match(t):
        return "You're welcome! Ask another question whenever you like."
    if BYE.match(t):
        return "Goodbye! Come back any time to explore your electricity data."
    if WHOAREYOU.search(t):
        return ("I'm the **Energy Assistant** for the Household Electricity Consumption & Bill Forecasting System. "
                "I only read from approved database views, I never modify data, and every number I give you comes from query results.")
    if HOWAREYOU.search(t):
        return "I'm running fine, thanks for asking! What would you like to know about the electricity data?"
    if HELP.search(t) and not extract_slots(t):
        return capabilities_text()
    return None


# ---------------------------------------------------------------------------
# 8. LLM helpers: router, text-to-SQL, grounded phrasing
# ---------------------------------------------------------------------------
def _catalogue_prompt() -> str:
    return "\n".join(f'- "{i.id}": {i.description}' for i in INTENTS)


def llm_route(question: str, history: List[dict]) -> Optional[Dict[str, Any]]:
    """Ask the LLM to pick ONE intent id (closed set) and optional slots. Returns None if unsure/unavailable."""
    sys_msg = (
        "You route questions for an electricity data assistant. Choose the single best intent id from this closed list, "
        'or "none" if the question is not about electricity consumption, bills, tariffs, forecasts, data quality or alerts.\n'
        + _catalogue_prompt() +
        '\nReply ONLY with JSON: {"intent": "<id or none>", "customer": <5-digit id or null>, "season": <Winter|Spring|Summer|Autumn|null>, '
        '"n": <int or null>, "kwh": <number or null>, "scheme": <Flat|Time_of_Use|Peak_Valley|Dynamic_Pricing|null>}'
    )
    recent = [m for m in history if m["role"] in ("user", "assistant")][-6:-1]
    msgs = [{"role": "system", "content": sys_msg}] + [{"role": m["role"], "content": m["content"][:400]} for m in recent] + [{"role": "user", "content": question}]
    try:
        raw = _llm_chat(msgs, json_mode=True, timeout=25)
        data = json.loads(re.search(r"\{.*\}", raw, re.S).group(0))
    except Exception:
        return None
    iid = str(data.get("intent", "none"))
    if iid not in INTENT_BY_ID and iid != "none":
        return None
    out: Dict[str, Any] = {"intent": iid, "slots": {}}
    if isinstance(data.get("customer"), (int, float)) and 10001 <= int(data["customer"]) <= 10750:
        out["slots"]["customer"] = int(data["customer"])
    if data.get("season") in SEASONS:
        out["slots"]["season"] = data["season"]
    if isinstance(data.get("n"), (int, float)) and 1 <= int(data["n"]) <= 50:
        out["slots"]["n"] = int(data["n"])
    if isinstance(data.get("kwh"), (int, float)) and 0 <= float(data["kwh"]) <= 100000:
        out["slots"]["kwh"] = float(data["kwh"])
    if data.get("scheme") in SCHEMES:
        out["slots"]["scheme"] = data["scheme"]
    return out


def _schema_prompt() -> str:
    return "\n".join(f"- {v} ({', '.join(c)})" for v, c in ALLOWED_VIEWS.items())


def llm_text_to_sql(question: str) -> Optional[str]:
    sys_msg = (
        "You translate a question into ONE read-only Oracle SQL SELECT over these views ONLY (exact names, never invent columns):\n"
        + _schema_prompt() +
        "\nRules: single SELECT; no comments; no semicolons; use FETCH FIRST n ROWS ONLY for limits; "
        'no DML/DDL. Reply ONLY JSON: {"sql": "SELECT ..."}'
    )
    try:
        raw = _llm_chat([{"role": "system", "content": sys_msg}, {"role": "user", "content": question}], json_mode=True, timeout=40)
        return str(json.loads(re.search(r"\{.*\}", raw, re.S).group(0))["sql"])
    except Exception:
        return None


_NUM = re.compile(r"-?\d[\d,]*(?:\.\d+)?")


def _numbers(text: str) -> List[float]:
    out = []
    for m in _NUM.findall(text):
        try:
            out.append(float(m.replace(",", "")))
        except ValueError:
            pass
    return out


def numbers_are_grounded(answer: str, facts: str) -> bool:
    """True iff every number in `answer` also occurs (allowing rounding) in `facts`."""
    fact_nums = _numbers(facts)
    for m in _NUM.findall(answer):
        val = float(m.replace(",", ""))
        dec = len(m.split(".")[1]) if "." in m else 0
        tol = 0.5 * 10 ** (-dec) + 1e-9
        if not any(abs(val - f) <= tol for f in fact_nums):
            return False
    return True


def llm_rephrase(question: str, facts_md: str) -> Optional[str]:
    sys_msg = (
        "You are a friendly energy-data assistant. Rewrite the FACTS as a short, clear answer (max 120 words) to the user's question. "
        "Use ONLY numbers that appear in FACTS - never compute new numbers, never add outside knowledge. Keep markdown bold for key figures."
    )
    try:
        out = _llm_chat([{"role": "system", "content": sys_msg}, {"role": "user", "content": f"Question: {question}\n\nFACTS:\n{facts_md}"}],
                        temperature=0.2, timeout=45)
    except Exception:
        return None
    if not out or not numbers_are_grounded(out, facts_md):
        return None
    return out


def generic_table_answer(df: pd.DataFrame) -> str:
    if df.empty:
        return "The authorised views returned no matching rows for that question."
    lines = [f"I found **{len(df)}** row(s). Here are the first {min(len(df), 10)}:\n"]
    for _, r in df.head(10).iterrows():
        lines.append("- " + " | ".join(f"**{k}**: {fmt(v, 3) if isinstance(v, float) else v}" for k, v in r.items() if pd.notna(v)))
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# 9. Orchestration
# ---------------------------------------------------------------------------
def _context_defaults() -> Dict[str, Any]:
    return {"intent": None, "slots": {}}


def _run_intent(intent: Intent, slots: Dict[str, Any]) -> Tuple[Dict[str, pd.DataFrame], List[str]]:
    if intent.id == "customer" and "customer" not in slots:
        raise ValueError("Please include a customer ID, e.g. *customer 10001* (IDs run from 10001 to 10750).")
    if intent.id == "bill_estimate" and "kwh" not in slots:
        raise ValueError("Tell me how many kWh, e.g. *How much would 60 kWh cost?*")
    if "customer" in slots and not (10001 <= int(slots["customer"]) <= 10750):
        raise ValueError(f"Customer ID {slots['customer']} does not exist. Valid IDs run from 10001 to 10750.")
    sqls = intent.build(slots)
    frames = {}
    for k, sql in sqls.items():
        frames[k] = run_readonly_query(sql)
    return frames, list(sqls.values())


def chat_with_system(messages: List[dict], context: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
    """Main entry point used by the website. Returns answer text + the evidence behind it.

    Result keys: answer, sql, rows, chart, followups, intent, source, llm (bool), context
    """
    ctx = dict(context or _context_defaults())
    question = next((m["content"] for m in reversed(messages) if m["role"] == "user"), "").strip()
    base = {"answer": "", "sql": "", "rows": pd.DataFrame(), "chart": None, "followups": [], "intent": None, "source": "guard", "llm": False, "context": ctx}

    if not question:
        base["answer"] = "Please type a question."
        return base
    if len(question) > 1000:
        base["answer"] = "That message is too long. Please keep questions under 1,000 characters."
        return base

    # --- guards -------------------------------------------------------------
    if INJECTION.search(question):
        base["answer"] = ("I can't change my rules or role. I'm a **read-only** assistant that answers from approved electricity views. "
                          "Ask me about consumption, bills, forecasts, spikes or data quality.")
        base["followups"] = SUGGESTIONS[:3]
        return base
    if WRITE_ATTEMPT.search(question) and not re.search(r"\b(change|affect|impact|influence|update[sd]? tariff history|trend|changes?)\b.*\b(usage|consumption|bill|kwh|rate)\b", question, re.I):
        base["answer"] = ("I'm **read-only** - I can't modify, delete or create data. "
                          "Use the portal tabs (Consumer, Billing Officer, Admin) for actions, which enforce role checks and audit logging.")
        base["followups"] = SUGGESTIONS[:3]
        return base
    chat = smalltalk(question)
    if chat:
        base["answer"] = chat
        base["followups"] = SUGGESTIONS[:3]
        return base

    # --- route ---------------------------------------------------------------
    slots = extract_slots(question)
    ranked = score_intents(question, slots)
    source = "rules"
    llm_used = False
    intent_id: Optional[str] = ranked[0][0] if ranked and ranked[0][1] >= 3 else None

    ambiguous = len(ranked) > 1 and ranked[0][1] - ranked[1][1] <= 1 and ranked[0][1] < 6
    if (intent_id is None or ambiguous) and ollama_status()["online"]:
        routed = llm_route(question, messages)
        if routed:
            llm_used = True
            if routed["intent"] == "none":
                intent_id = None if intent_id is None else intent_id
                if not ranked:
                    intent_id = "__none__"
            else:
                intent_id = routed["intent"]
                source = "llm-router"
                for k, v in routed["slots"].items():
                    slots.setdefault(k, v)

    # follow-up: "what about winter?", "top 10", "and for customer 10108?"
    if intent_id in (None, "__none__") and ctx.get("intent") and slots and not ranked:
        intent_id = ctx["intent"]
        merged = dict(ctx.get("slots", {}))
        merged.update(slots)
        slots = merged
        source = "follow-up"

    # --- free-form SQL, last resort -------------------------------------------
    if intent_id in (None, "__none__"):
        data_word = re.search(r"\b(kwh|energy|electric\w*|bill\w*|consum\w*|usage|power|meter\w*|household\w*|customer\w*|tariff\w*|rwf|forecast\w*)\b", question, re.I)
        if data_word and ollama_status()["online"]:
            sql = llm_text_to_sql(question)
            if sql:
                try:
                    safe = validate_view_only_sql(sql)
                    df = run_readonly_query(safe)
                    facts = generic_table_answer(df)
                    answer = (llm_rephrase(question, facts) if not df.empty else None) or facts
                    base.update(answer=answer, sql=safe, rows=df, intent="free_sql", source="llm-sql", llm=True,
                                followups=SUGGESTIONS[:3])
                    return base
                except Exception:
                    pass
        base["answer"] = (
            "I couldn't match that to something I can answer from the approved data views. "
            "I cover **consumption patterns, EV/solar impact, seasons, month-end forecasts, spikes, tariffs, bill estimates, budget alerts and data quality**.\n\n"
            "Try one of the suggestions below, or type *help*."
        )
        base["followups"] = SUGGESTIONS[:4]
        base["llm"] = llm_used
        return base

    intent = INTENT_BY_ID[intent_id]
    try:
        frames, sqls = _run_intent(intent, slots)
        res = intent.compose(frames, slots)
    except ValueError as exc:  # user-facing problems (missing id, unknown customer)
        base.update(answer=f"{exc}", intent=intent_id, source=source, followups=intent.examples[:2], llm=llm_used)
        return base
    except Exception as exc:  # noqa: BLE001
        base.update(answer=f"Sorry - I couldn't read the data for that question ({type(exc).__name__}). Please try again or rephrase.",
                    intent=intent_id, source=source, llm=llm_used)
        return base

    answer = res.text
    if ollama_status()["online"] and intent.id not in ("tariff", "bill_estimate", "etl"):
        phrased = llm_rephrase(question, res.text)
        if phrased:
            # keep exact figures visible: show the model's phrasing first, the verified facts below
            answer = phrased + "\n\n---\n" + res.text
            llm_used = True

    ctx.update(intent=intent_id, slots=slots)
    primary = frames.get("main", pd.DataFrame())
    shown = res.table if res.table is not None else primary
    base.update(answer=answer, sql="\n\n".join(sqls), rows=shown, chart=res.chart, followups=res.followups or intent.examples[:3],
                intent=intent_id, source=source, llm=llm_used, context=ctx)
    return base


# ---- backwards-compatible helpers (used by earlier scripts/tests) -----------
def ask_system(question: str, conn: Any = None) -> dict:
    res = chat_with_system([{"role": "user", "content": question}])
    return {"question": question, "sql": res["sql"], "rows": res["rows"], "answer": res["answer"]}


def fallback_sql_from_question(question: str) -> str:
    slots = extract_slots(question)
    ranked = score_intents(question, slots)
    iid = ranked[0][0] if ranked else "overview"
    sqls = INTENT_BY_ID[iid].build(slots if iid not in ("customer", "bill_estimate") else {"customer": slots.get("customer", 10001)})
    return sqls["main"]
