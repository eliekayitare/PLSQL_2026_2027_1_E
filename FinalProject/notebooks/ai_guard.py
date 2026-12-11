"""Safety layer of "Ask CineRate".

The language model writes SQL, but nothing it writes reaches Oracle before this guard accepts it.
Layer 1 (this file): one SELECT statement, only v_ai_* views, no DML / DDL / PL/SQL, no comments, row limit added.
Layer 2 (Oracle)   : the connection is AI_READER, which has CREATE SESSION and SELECT on the v_ai_* views only.
Even if layer 1 had a bug, layer 2 cannot read a table or change a row.
"""
import re

MAX_ROWS = 50


class GuardError(ValueError):
    """The generated SQL was refused."""


_FORBIDDEN = re.compile(
    r"\b(insert|update|delete|merge|drop|alter|create|grant|revoke|truncate|execute|exec|call|begin|"
    r"declare|commit|rollback|savepoint|lock|into|dbms_\w*|utl_\w*|sys\.\w*|all_\w+|user_\w+|dba_\w+|v\$\w+)\b",
    re.I,
)
_TABLE_REF = re.compile(r"\b(?:from|join)\s+([A-Za-z_][\w$#]*(?:\.[A-Za-z_][\w$#]*)?)", re.I)
_COMMA_JOIN = re.compile(r"\bfrom\s+[\w$#.]+(?:\s+(?:as\s+)?\w+)?\s*,", re.I)


def extract_sql(llm_text):
    """Take the SQL out of the model reply. Returns None when the model says the views cannot answer."""
    text = (llm_text or "").strip()
    text = re.sub(r"^```(?:sql)?\s*|\s*```$", "", text, flags=re.I).strip()
    if not text or text.upper().startswith("NO_DATA"):
        return None
    return text


def validate_sql(sql):
    """Return the SQL to run (with a row limit) or raise GuardError."""
    s = (sql or "").strip()
    s = s.rstrip(";").strip()
    if not s:
        raise GuardError("empty statement")
    if ";" in s:
        raise GuardError("only one statement is allowed")
    if "--" in s or "/*" in s:
        raise GuardError("comments are not allowed")
    if not re.match(r"^(select|with)\b", s, re.I):
        raise GuardError("only SELECT statements are allowed")
    bad = _FORBIDDEN.search(s)
    if bad:
        raise GuardError(f"forbidden word: {bad.group(0)}")
    if _COMMA_JOIN.search(s):
        raise GuardError("use JOIN ... ON, not a comma between tables")
    refs = _TABLE_REF.findall(s)
    if not refs:
        raise GuardError("no v_ai_ view is used")
    ctes = {m.lower() for m in re.findall(r"(?:\bwith|,)\s*([A-Za-z_]\w*)\s+as\s*\(", s, re.I)}
    for ref in refs:
        if ref.lower() in ctes:          # a name defined by WITH ... AS (...) is not a table
            continue
        name = ref.split(".")[-1].lower()
        owner_ok = "." not in ref or ref.split(".")[0].lower() == "cinerate"
        if not (name.startswith("v_ai_") and owner_ok):
            raise GuardError(f"only v_ai_* views may be read, not {ref}")
    return f"SELECT * FROM ({s}) FETCH FIRST {MAX_ROWS} ROWS ONLY"
