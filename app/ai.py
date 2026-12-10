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

SQL_PROMPT = """You write ONE Oracle SQL SELECT about UK road collisions in 2025.
Use ONLY these views and ONLY the columns listed (each row is already a total, so always SUM() the count columns):
{schema}
{values}
Examples:
Q: Which 3 local authorities had the most collisions?
SQL: SELECT local_authority, SUM(collisions) AS collisions FROM v_ai_area_summary GROUP BY local_authority ORDER BY collisions DESC FETCH FIRST 3 ROWS ONLY
Q: How many fatal collisions happened in rain?
SQL: SELECT weather, SUM(fatal_collisions) AS fatal_collisions FROM v_ai_conditions WHERE weather LIKE 'Raining%' GROUP BY weather
Q: Which month had the most casualties?
SQL: SELECT month_name, SUM(casualties) AS casualties FROM v_ai_monthly_trend GROUP BY month_number, month_name ORDER BY casualties DESC FETCH FIRST 1 ROWS ONLY
Q: How many pedestrians were killed?
SQL: SELECT SUM(casualties) AS killed_pedestrians FROM v_ai_casualty_summary WHERE casualty_class = 'Pedestrian' AND casualty_severity = 'Fatal'
Q: Are crashes on wet roads more deadly than on dry roads?
SQL: SELECT road_surface, SUM(collisions) AS collisions, ROUND(100 * SUM(fatal_collisions) / SUM(collisions), 2) AS fatal_pct FROM v_ai_conditions WHERE road_surface IN ('Dry', 'Wet or damp') GROUP BY road_surface
Q: Which police forces does the chosen model warn about?
SQL: SELECT police_force, week_start, predicted_collisions, warning_threshold FROM v_ai_forecasts WHERE exceeds_threshold = 'Y' ORDER BY week_start
Q: Where are the 5 most dangerous spots?
SQL: SELECT rank_no, local_authority, main_road, collisions, fatal, serious FROM v_ai_hotspots ORDER BY rank_no FETCH FIRST 5 ROWS ONLY
Q: What is the capital of France?
SQL: NO_ANSWER
{error_hint}
Meaning of common words: "no street lights" / "unlit road" = light_condition 'Darkness - no lighting';
"street lights on" = 'Darkness - lights lit'; "daylight" / "daytime" = 'Daylight'; "fatal" = killed.
Write only the SQL (no explanation, no semicolon). Oracle syntax: FETCH FIRST n ROWS ONLY, never LIMIT.
Only use FETCH FIRST when the question asks for a number of items or for "the most"/"the least"; to compare things, return every group being compared.
Q: {question}
SQL:"""

ANSWER_PROMPT = """You are the assistant of a road-safety database. Answer the question using ONLY the query result below.
- Quote the numbers exactly as they appear in the result; do not estimate or invent any number, place or cause.
- If the result does not contain the answer, say: "The system's data does not answer that."
- Always answer in full sentences that repeat what was asked, e.g. "364 pedestrians were killed in road collisions in 2025."
  Never answer with a bare number.
- 1 to 4 short sentences, plain English, no SQL.

Question: {question}
Query result ({n} rows, CSV):
{table}

Answer:"""


class AiUnavailable(Exception):
    pass


def _generate(prompt: str, temperature: float = 0.0, num_predict: int = 200) -> str:
    try:
        r = requests.post(f"{OLLAMA_URL}/api/generate",
                          json={"model": OLLAMA_MODEL, "prompt": prompt, "stream": False,
                                "options": {"temperature": temperature, "num_ctx": 4096, "num_predict": num_predict}},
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


# which views a question needs (keeps the prompt short = faster and fewer mistakes on a small CPU model)
TOPICS = {
    "V_AI_MONTHLY_TREND": ["month", "january", "february", "march", "april", "may", "june", "july", "august",
                           "september", "october", "november", "december", "season", "trend"],
    "V_AI_TIME_PATTERNS": ["hour", "day", "weekend", "weekday", "morning", "evening", "night", "time", "monday",
                           "friday", "saturday", "sunday"],
    "V_AI_CONDITIONS": ["weather", "rain", "snow", "fog", "wind", "surface", "wet", "ice", "dark", "light", "speed",
                        "mph", "road type", "roundabout", "dual", "urban", "rural"],
    "V_AI_SITE_FACTORS": ["junction", "hazard", "roadworks", "crossing", "signal", "special condition"],
    "V_AI_VEHICLE_INVOLVEMENT": ["vehicle", "car", "motorcycle", "bike", "cycle", "bus", "lorry", "goods", "van",
                                 "taxi", "driver", "manoeuvre", "skid", "overturn"],
    "V_AI_CASUALTY_SUMMARY": ["casualt", "killed", "injur", "pedestrian", "passenger", "child", "age", "male",
                              "female", "women", "men", "died", "death", "hurt"],
    "V_AI_FORECASTS": ["forecast", "predict", "next week", "threshold", "future", "warning", "warn"],
    "V_AI_MODEL_COMPARISON": ["model", "mae", "rmse", "accuracy", "error"],
    "V_AI_RISK_ALERTS": ["alert"],
    "V_AI_HOTSPOTS": ["hotspot", "spot", "dangerous road", "worst road", "which road", "stretch", "location"],
}


def pick_views(question: str, schema: dict) -> list[str]:
    q = question.lower()
    def hit(words):  # whole-word prefix match: "ice" must not match "police"
        return any(re.search(r"\b" + re.escape(w), q) for w in words)
    views = [v for v, words in TOPICS.items() if v in schema and hit(words)]
    if not views or hit(["area", "where", "force", "authorit", "region", "city", "place", "council", "county"]):
        views.insert(0, "V_AI_AREA_SUMMARY")
    return views[:3]


def schema_text(schema: dict, views: list[str] | None = None) -> str:
    views = views or list(schema)
    return "\n".join(f"- {v.lower()}({', '.join(c.lower() for c, _ in schema[v])})" for v in views)


def values_text(values: dict, schema: dict | None = None, views: list[str] | None = None) -> str:
    cols = None
    if schema and views:
        cols = {c for v in views for c, _ in schema[v]}
    lines = [f"- {c.lower()}: {', '.join(repr(x) for x in vs[:12])}"
             for c, vs in values.items() if (cols is None or c in cols) and len(vs) <= 12]
    return ("Exact text values you can filter on:\n" + "\n".join(lines)) if lines else ""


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
            hint = (f"\nYour previous query was: {sql}\nIt failed with: {last_error}\n"
                    "Use only the listed columns and write a corrected query.\n") if last_error else ""
            views = pick_views(question, schema)
            raw = _generate(SQL_PROMPT.format(schema=schema_text(schema, views), values=values_text(values, schema, views),
                                              question=question, error_hint=hint), num_predict=220)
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
    "Top 10 accident hotspots":
        "SELECT rank_no, local_authority, main_road, collisions, fatal, serious, risk_score FROM v_ai_hotspots "
        "ORDER BY rank_no FETCH FIRST 10 ROWS ONLY",
    "Forces forecast above threshold":
        "SELECT police_force, week_start, model_name, predicted_collisions, warning_threshold FROM v_ai_forecasts "
        "WHERE exceeds_threshold = 'Y' ORDER BY week_start",
}
