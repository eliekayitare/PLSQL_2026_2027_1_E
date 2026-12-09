"""
ai.py - "Ask your system": natural-language questions answered ONLY from the
RSAMS data, using a local Ollama model.

Safety chain (defence in depth):
 1. the model only sees the column lists of the read-only V_AI_* views;
 2. the SQL it writes is checked by PL/SQL (PKG_CHAT.VALIDATE_AI_SQL):
    SELECT only, no DML/DDL/PL/SQL, no dictionary/system objects, V_AI_* only;
 3. it runs as RSAMS_AI, an Oracle account that physically has nothing but
    SELECT on those views - it cannot change or even see the base tables;
 4. the answer is written from the returned rows only; empty result -> the
    assistant says it has no data instead of guessing;
 5. every question, SQL and answer is logged by PKG_CHAT.LOG_QUESTION.
"""
from __future__ import annotations

import os
import re

import pandas as pd
import requests

import db

OLLAMA_URL = os.environ.get("OLLAMA_URL", "http://localhost:11434")
OLLAMA_MODEL = os.environ.get("OLLAMA_MODEL", "qwen2.5:3b")

SQL_PROMPT = """You write ONE Oracle SQL query that answers a question about UK road collisions in 2025.

You may ONLY use these read-only views (each row is already an aggregate, so use SUM() over the count columns):
{schema}

Known text values (use them exactly in WHERE filters):
{values}

Rules:
- Return ONLY the SQL, no explanation, no markdown, no semicolon.
- Oracle syntax: use FETCH FIRST n ROWS ONLY (never LIMIT); string literals in single quotes.
- Never use INSERT, UPDATE, DELETE, MERGE, DDL or PL/SQL.
- Prefer GROUP BY with SUM(collisions) / SUM(casualties) / SUM(vehicles_involved) and ORDER BY ... DESC.
- If the question cannot be answered from these views, return exactly: NO_ANSWER
{error_hint}
Question: {question}
SQL:"""

ANSWER_PROMPT = """You are the assistant of a road-safety database. Answer the question using ONLY the query result below.
- Quote the numbers exactly as they appear in the result; do not estimate or invent any number, place or cause.
- If the result does not contain the answer, say: "The system's data does not answer that."
- 2 to 4 short sentences, plain English, no SQL.

Question: {question}
Query result ({n} rows, CSV):
{table}

Answer:"""


class AiUnavailable(Exception):
    pass


def _generate(prompt: str, temperature: float = 0.0) -> str:
    try:
        r = requests.post(f"{OLLAMA_URL}/api/generate",
                          json={"model": OLLAMA_MODEL, "prompt": prompt, "stream": False,
                                "options": {"temperature": temperature, "num_ctx": 8192}},
                          timeout=180)
    except requests.RequestException as exc:
        raise AiUnavailable(f"Ollama is not running at {OLLAMA_URL}. Start it, then run: ollama pull {OLLAMA_MODEL}") from exc
    if r.status_code != 200:
        raise AiUnavailable(f"Ollama error {r.status_code}: {r.text[:200]}")
    return r.json().get("response", "").strip()


def ollama_status() -> tuple[bool, str]:
    try:
        tags = requests.get(f"{OLLAMA_URL}/api/tags", timeout=3).json()
        names = [m["name"] for m in tags.get("models", [])]
        if not any(n.split(":")[0] == OLLAMA_MODEL.split(":")[0] and (":" not in OLLAMA_MODEL or n == OLLAMA_MODEL) for n in names):
            return False, f"Ollama is running but model '{OLLAMA_MODEL}' is not pulled. Run: ollama pull {OLLAMA_MODEL}"
        return True, f"Ollama ready - model {OLLAMA_MODEL}"
    except requests.RequestException:
        return False, f"Ollama is not running at {OLLAMA_URL}"


def schema_text(schema: dict) -> str:
    return "\n".join(f"- {v.lower()}({', '.join(c.lower() for c, _ in cols)})" for v, cols in schema.items())


def values_text(values: dict) -> str:
    return "\n".join(f"- {c.lower()}: {', '.join(repr(x) for x in vs)}" for c, vs in values.items())


def _clean_sql(text: str) -> str:
    text = re.sub(r"^```(?:sql)?|```$", "", text.strip(), flags=re.I | re.M).strip()
    m = re.search(r"\b(WITH|SELECT)\b.*", text, flags=re.I | re.S)
    return (m.group(0) if m else text).strip().rstrip(";").strip()


def ask(conn, question: str, schema: dict, values: dict, fixed_sql: str | None = None) -> dict:
    """Returns {status, answer, sql, data}. conn = the logged-in RSAMS_APP connection."""
    result = {"status": "ERROR", "answer": "", "sql": None, "data": None}
    sql, last_error = fixed_sql, None
    attempts = 1 if fixed_sql else 2
    for _ in range(attempts):
        if not fixed_sql:
            hint = f"\nYour previous query failed with: {last_error}\nWrite a corrected query.\n" if last_error else ""
            raw = _generate(SQL_PROMPT.format(schema=schema_text(schema), values=values_text(values),
                                              question=question, error_hint=hint))
            if "NO_ANSWER" in raw.upper():
                result.update(status="NO_DATA", answer="The system's data does not answer that question. "
                              "I can answer questions about where, when and under which conditions collisions happened, "
                              "vehicles involved, casualty severity and the collision forecasts.")
                break
            sql = _clean_sql(raw)
        result["sql"] = sql
        try:
            safe_sql = db.call_func(conn, "pkg_chat.validate_ai_sql", str, [sql])   # PL/SQL guard
        except db.RsamsError as exc:
            result.update(status="BLOCKED", answer=f"I can't run that: {exc.message}")
            last_error = exc.message
            continue
        try:
            data = db.ai_query(safe_sql)                                            # read-only account
        except db.RsamsError as exc:
            last_error = exc.message
            result.update(status="ERROR", answer=f"The query failed: {exc.message}")
            continue
        result["data"] = data
        if data.empty or data.dropna(how="all").empty:
            result.update(status="NO_DATA", answer="No matching data was found in the system for that question.")
        else:
            table = data.head(50).to_csv(index=False)
            try:
                answer = _generate(ANSWER_PROMPT.format(question=question, n=len(data), table=table))
            except AiUnavailable:
                answer = "Here is the result from the database."
            result.update(status="ANSWERED", answer=answer)
        break
    try:
        db.call(conn, "pkg_chat.log_question", [question, result["sql"], result["answer"], result["status"]])
    except db.RsamsError:
        pass
    return result


# Ready-made questions: fixed, reviewed SQL (still validated by PKG_CHAT), so the
# assistant can show data even when the language model is offline.
QUICK = {
    "Top 10 local authorities by collisions":
        "SELECT local_authority, police_force, SUM(collisions) AS collisions, SUM(fatal_collisions) AS fatal "
        "FROM v_ai_area_summary GROUP BY local_authority, police_force ORDER BY collisions DESC FETCH FIRST 10 ROWS ONLY",
    "Collisions per month":
        "SELECT month_number, month_name, SUM(collisions) AS collisions, SUM(fatal_collisions) AS fatal "
        "FROM v_ai_monthly_trend GROUP BY month_number, month_name ORDER BY month_number",
    "Casualties by severity":
        "SELECT casualty_severity, SUM(casualties) AS casualties FROM v_ai_casualty_summary "
        "GROUP BY casualty_severity ORDER BY casualties DESC",
    "Fatal rate by light condition":
        "SELECT light_condition, SUM(collisions) AS collisions, ROUND(100*SUM(fatal_collisions)/SUM(collisions),2) AS fatal_pct "
        "FROM v_ai_conditions GROUP BY light_condition ORDER BY fatal_pct DESC",
    "Forces forecast above threshold":
        "SELECT police_force, week_start, model_name, predicted_collisions, warning_threshold FROM v_ai_forecasts "
        "WHERE exceeds_threshold = 'Y' ORDER BY week_start",
}
