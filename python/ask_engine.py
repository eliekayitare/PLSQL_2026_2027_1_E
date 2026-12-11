
import json
import re
import urllib.error
import urllib.request

import pandas as pd
from db_config import connect, _read_env_file

OLLAMA_URL = "http://localhost:11434/api/chat"
OWNER = "AIR_QUALITY"
MAX_ROWS = 50

FORBIDDEN = re.compile(
    r"\b(insert|update|delete|merge|drop|alter|truncate|create|grant|revoke|execute|exec|begin|declare|"
    r"call|commit|rollback|lock|into|dbms_\w+|utl_\w+)\b", re.IGNORECASE)

SQL_RULES = """You write ONE Oracle SQL SELECT statement that answers the user's question using ONLY the views listed below.
Rules:
- Output only the SQL. No explanation, no markdown, no semicolon.
- Use only the listed views and their listed columns. Never invent a view or a column.
- Oracle syntax: limit rows with FETCH FIRST n ROWS ONLY (never LIMIT). Do not use WITH. Use JOIN, never a comma between tables.
- Text values are case sensitive: compare names with UPPER(column) = UPPER('value').
- Dates are in September 2021. report_date is a DATE: write it like DATE '2021-09-05'.
- PM2.5 is in micrograms per cubic metre. The WHO daily guideline is 15. Hours are Kigali local time.
- "Unhealthy or worse" means alert_level >= 4. Alert levels: 1 Good, 2 Moderate, 3 Unhealthy for Sensitive Groups, 4 Unhealthy, 5 Very Unhealthy, 6 Hazardous.
- If the question cannot be answered with these views (for example weather, other cities, people, opinions, or anything not in the views), output exactly: NO_DATA
- Never write INSERT, UPDATE, DELETE or anything that changes data.

THE VIEWS
"""


# ----------------------------------------------------------------- Oracle side
def open_ai_connection():
    """Connect as the READ-ONLY user (AI_USER / AI_PASSWORD in the .env file)."""
    connection = connect(prefix="AI")
    cursor = connection.cursor()
    cursor.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {OWNER}")     
    return connection, cursor


def read_schema(cursor):
    """Ask Oracle which v_ai_* views this user may read, with their columns and descriptions."""
    like = "TABLE_NAME LIKE 'V\\_AI\\_%' ESCAPE '\\'"
    cursor.execute(f"SELECT table_name, column_name, data_type FROM all_tab_columns "
                   f"WHERE owner = '{OWNER}' AND {like} ORDER BY table_name, column_id")
    columns = cursor.fetchall()
    cursor.execute(f"SELECT table_name, comments FROM all_tab_comments WHERE owner = '{OWNER}' AND {like}")
    view_notes = {name.lower(): note or "" for name, note in cursor.fetchall()}
    cursor.execute(f"SELECT table_name, column_name, comments FROM all_col_comments "
                   f"WHERE owner = '{OWNER}' AND {like} AND comments IS NOT NULL")
    column_notes = {(v.lower(), c.lower()): note for v, c, note in cursor.fetchall()}

    views = {}
    for view, column, data_type in columns:
        views.setdefault(view.lower(), []).append((column.lower(), data_type))
    text = []
    for view, cols in views.items():
        lines = [f"{view}: {view_notes.get(view, '')}"]
        for column, data_type in cols:
            note = column_notes.get((view, column), "")
            lines.append(f"    {column} ({data_type.lower()}){' - ' + note if note else ''}")
        text.append("\n".join(lines))
    return "\n\n".join(text), sorted(views)


# ----------------------------------------------------------------- the safety guard
def check_sql(sql, allowed_views):
    """Return (True, '') if the SQL is safe to run, otherwise (False, the reason)."""
    s = sql.strip().rstrip(";").strip()
    if not s:
        return False, "the SQL is empty"
    if not re.match(r"(?is)^select\b", s):
        return False, "the SQL must start with SELECT (WITH is not allowed)"
    if ";" in s:
        return False, "only one statement is allowed"
    if "--" in s or "/*" in s:
        return False, "comments are not allowed"
    bad = FORBIDDEN.search(s)
    if bad:
        return False, f"the word '{bad.group(0)}' is not allowed"
    if re.search(r"(?is)\bfrom\s+[\w\.]+(?:\s+(?:as\s+)?\w+)?\s*,", s):
        return False, "use JOIN instead of a comma between tables"
    names = re.findall(r"(?is)\b(?:from|join)\s+([A-Za-z_][\w\.]*)", s)
    if not names:
        return False, "no view found after FROM"
    for name in names:
        view = name.split(".")[-1].lower()
        if view not in allowed_views:
            return False, f"'{name}' is not one of the allowed views"
    return True, ""


def views_used(sql):
    return sorted({n.split(".")[-1].lower() for n in re.findall(r"(?is)\b(?:from|join)\s+([A-Za-z_][\w\.]*)", sql)})


# ----------------------------------------------------------------- the local AI (Ollama)
def model_name():
    return _read_env_file().get("OLLAMA_MODEL") or "llama3.2"


def chat(messages):
    body = json.dumps({"model": model_name(), "messages": messages, "stream": False,
                       "options": {"temperature": 0}}).encode("utf-8")
    request = urllib.request.Request(OLLAMA_URL, data=body, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=600) as response:
            return json.loads(response.read().decode("utf-8"))["message"]["content"]
    except urllib.error.URLError as error:
        raise RuntimeError("Cannot reach Ollama at localhost:11434. Is Ollama installed and running, "
                           f"and is the model '{model_name()}' downloaded? ({error})")


def clean_sql(reply):
    """The model may add ```sql fences or a trailing semicolon. Remove them."""
    text = reply.strip()
    fenced = re.search(r"(?is)```(?:sql)?\s*(.*?)```", text)
    if fenced:
        text = fenced.group(1).strip()
    return text.rstrip(";").strip()


def ask(question, cursor, schema_text, allowed_views):
    """Returns a dictionary: status ('answered', 'no_data', 'refused', 'error'), answer, sql, rows, sources."""
    result = {"status": "error", "answer": "", "sql": "", "rows": None, "sources": []}
    messages = [{"role": "system", "content": SQL_RULES + schema_text},
                {"role": "user", "content": question}]

    sql, problem = "", ""
    for attempt in range(2):                                  
        reply = chat(messages)
        if reply.strip().upper().startswith("NO_DATA"):
            result.update(status="no_data", answer="I don't have that data. I can only answer questions about the "
            "air quality data in this system (readings, areas, hours, alerts, rejected rows, "
            "predictions and air quality levels).")
            return result
        sql = clean_sql(reply)
        ok, problem = check_sql(sql, allowed_views)
        if ok:
            try:
                cursor.execute(f"SELECT * FROM ({sql}) FETCH FIRST {MAX_ROWS} ROWS ONLY")
                columns = [c[0].lower() for c in cursor.description]
                rows = pd.DataFrame(cursor.fetchall(), columns=columns)
                result.update(sql=sql, rows=rows, sources=views_used(sql))
                break
            except Exception as error:                        
                ok, problem = False, str(error).splitlines()[0]
        messages += [{"role": "assistant", "content": reply},
                     {"role": "user", "content": f"That SQL was rejected: {problem}. Write a corrected single "
                                                 f"SELECT using only the listed views, or output NO_DATA."}]
    else:
        result.update(status="refused" if "allowed" in problem or "start with" in problem else "error", sql=sql,
                      answer="I could not turn that question into a safe, valid query on the air quality views, "
                             "so I will not guess an answer.")
        return result

    if result["rows"].empty:
        result.update(status="no_data", answer="The data has no rows for that question.")
        return result

    table = result["rows"].to_csv(index=False)
    answer = chat([
        {"role": "system", "content": "You answer using ONLY the rows given. Write 1 to 3 short sentences. "
                                      "Copy the numbers exactly as they appear. Do not add facts from outside the rows. "
                                      "If the rows do not answer the question, say so."},
        {"role": "user", "content": f"Question: {question}\n\nRows returned by the database:\n{table}"}])
    result.update(status="answered", answer=answer.strip())
    return result
