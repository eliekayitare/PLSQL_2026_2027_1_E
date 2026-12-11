from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import re
import urllib.request
import webbrowser
import oracledb

DB_USER = "education"
DB_PASS = "AUCA2025"
DB_DSN = "localhost:1521/XEPDB1"

OLLAMA_URL = "http://localhost:11434/api/chat"
OLLAMA_MODEL = "llama3.2"
HOST = "127.0.0.1"
PORT = 8050

CATALOG_VIEWS = {
    "USER_TABLES",
    "USER_VIEWS",
    "USER_TAB_COLUMNS",
    "USER_TRIGGERS",
    "USER_PROCEDURES",
    "USER_OBJECTS",
    "USER_CONSTRAINTS",
}


def get_schema_catalog():
  """Reads live tables, views, columns, and academic years from Oracle."""
  with oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN) as conn:
    with conn.cursor() as cur:
      cur.execute("SET TRANSACTION READ ONLY")

      cur.execute("""
                SELECT table_name, column_name, data_type
                FROM user_tab_columns
                ORDER BY table_name, column_id
            """)
      cols_map = {}
      all_columns = set()
      for tbl, col, dtype in cur.fetchall():
        cols_map.setdefault(tbl, []).append((col, dtype))
        all_columns.add(col)

      cur.execute("SELECT table_name FROM user_tables ORDER BY table_name")
      tables = [r[0] for r in cur.fetchall()]

      cur.execute("SELECT view_name FROM user_views ORDER BY view_name")
      views = [r[0] for r in cur.fetchall()]

      years = []
      if "ACADEMIC_YEARS" in tables:
        cur.execute("SELECT DISTINCT TO_CHAR(year_label) FROM academic_years")
        years = [str(r[0]) for r in cur.fetchall() if r[0] is not None]

      return {
          "tables": tables,
          "views": views,
          "columns": cols_map,
          "all_columns": all_columns,
          "years": years,
          "allowed_objects": set(tables) | set(views) | CATALOG_VIEWS,
      }


def execute_readonly_sql(sql: str, allowed_objects: set):
  """Validates and executes a strictly read-only SELECT query."""
  cleaned = sql.strip().rstrip(";")
  upper_sql = cleaned.upper()

  if not upper_sql.startswith("SELECT") and not upper_sql.startswith("WITH"):
    raise ValueError("Blocked: Only SELECT queries are allowed.")

  forbidden = [
      "INSERT",
      "UPDATE",
      "DELETE",
      "DROP",
      "ALTER",
      "TRUNCATE",
      "MERGE",
      "GRANT",
      "REVOKE",
      "EXEC",
      "EXECUTE",
      "BEGIN",
      "DECLARE",
      "CREATE",
      "COMMIT",
      "ROLLBACK",
  ]
  for kw in forbidden:
    if re.search(rf"\b{kw}\b", upper_sql):
      raise ValueError(f"Blocked: Keyword '{kw}' is forbidden in read-only mode.")

  cte_names = set(re.findall(r"\bWITH\s+([A-Z0-9_]+)\s+AS\b", upper_sql))
  refs = re.findall(r"\b(?:FROM|JOIN)\s+([A-Z0-9_.$]+)", upper_sql)
  if not refs:
    raise ValueError("Blocked: Query must read from an existing table or view.")

  for ref in refs:
    obj = ref.split(".")[-1]
    if obj not in allowed_objects and obj not in cte_names:
      raise ValueError(f"Not found in database: object '{obj}' does not exist.")

  with oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN) as conn:
    with conn.cursor() as cur:
      cur.execute("SET TRANSACTION READ ONLY")
      cur.execute(cleaned)
      cols = [d[0] for d in cur.description]
      raw_rows = cur.fetchall()
      rows = [
          [("" if v is None else str(v)) for v in row] for row in raw_rows
      ]
      return cols, rows, raw_rows


def has_meaningful_data(raw_rows) -> bool:
  if not raw_rows:
    return False
  for row in raw_rows:
    if any(val is not None and str(val).strip() != "" for val in row):
      return True
  return False


def count_all_table_rows(tables: list, allowed_objects: set):
  """Counts exact rows per table in the schema plus total rows."""
  breakdown = []
  total = 0
  for tbl in tables:
    # Skip staging/rejected if desired or include all schema tables clearly
    _, _, raw = execute_readonly_sql(
        f"SELECT COUNT(*) FROM {tbl}", allowed_objects
    )
    cnt = int(raw[0][0] or 0)
    total += cnt
    breakdown.append((tbl, cnt))
  return total, breakdown


def find_mentioned_object(q_tokens: set, q_lower: str, catalog: dict):
  """Finds a matching table or view name from singular/plural or partial words."""
  candidates = list(catalog["tables"]) + list(catalog["views"])
  # Exact or substring match
  for obj in sorted(candidates, key=len, reverse=True):
    low = obj.lower()
    if low in q_lower or low.rstrip("s") in q_lower:
      return obj

  # Friendly aliases
  aliases = {
      "enroll": "ENROLLMENTS",
      "enrollment": "ENROLLMENTS",
      "enrollments": "ENROLLMENTS",
      "student": "ENROLLMENTS",
      "students": "ENROLLMENTS",
      "book": "TEXTBOOK_ALLOCATIONS",
      "books": "TEXTBOOK_ALLOCATIONS",
      "textbook": "TEXTBOOK_ALLOCATIONS",
      "textbooks": "TEXTBOOK_ALLOCATIONS",
      "shortfall": "VW_RESOURCE_ALERTS_SUMMARY",
      "shortfalls": "VW_RESOURCE_ALERTS_SUMMARY",
      "alert": "ALERTS_AND_BUDGETS",
      "alerts": "ALERTS_AND_BUDGETS",
      "budget": "ALERTS_AND_BUDGETS",
      "budgets": "ALERTS_AND_BUDGETS",
      "audit": "AUDIT_LOG",
      "history": "AUDIT_LOG",
      "changes": "AUDIT_LOG",
      "school": "SCHOOLS",
      "schools": "SCHOOLS",
      "region": "REGIONS",
      "regions": "REGIONS",
      "grade": "GRADE_LEVELS",
      "grades": "GRADE_LEVELS",
      "year": "ACADEMIC_YEARS",
      "years": "ACADEMIC_YEARS",
      "staff": "STAFFING_RECORDS",
      "staffing": "STAFFING_RECORDS",
      "user": "USERS",
      "users": "USERS",
      "forecast": "VW_ENROLLMENT_FORECAST_2METHODS",
      "forecasts": "VW_ENROLLMENT_FORECAST_2METHODS",
      "prediction": "VW_ENROLLMENT_FORECAST_2METHODS",
      "trend": "VW_ENROLLMENT_TRENDS",
      "trends": "VW_ENROLLMENT_TRENDS",
  }
  for tok in q_tokens:
    if tok in aliases and aliases[tok] in catalog["allowed_objects"]:
      return aliases[tok]
  return None


def smart_natural_language_router(question: str, catalog: dict):
  """Understands flexible everyday questions and maps them to read-only SQL."""
  q = question.strip()
  q_lower = q.lower()
  tokens = set(re.findall(r"[a-z0-9_]+", q_lower))

  # 1. Row count questions ("how many rows in database?", "count rows", "total rows")
  is_count_q = bool(
      tokens
      & {
          "count",
          "how many",
          "rows",
          "row",
          "records",
          "record",
          "total",
          "number",
      }
      or "how many" in q_lower
  )
  mentions_object_word = bool(
      tokens
      & {
          "table",
          "tables",
          "view",
          "views",
          "trigger",
          "triggers",
          "procedure",
          "procedures",
          "function",
          "functions",
          "package",
          "packages",
          "column",
          "columns",
      }
  )

  if is_count_q and not mentions_object_word:
    specific_obj = find_mentioned_object(tokens, q_lower, catalog)
    if specific_obj:
      sql = f"SELECT COUNT(*) AS row_count FROM {specific_obj}"
      return {
          "mode": "sql",
          "sql": sql,
          "explanation": f"Row count in {specific_obj}:",
      }
    return {
        "mode": "db_row_counts",
        "explanation": (
            f"Total rows across all {len(catalog['tables'])} tables in"
            f" {DB_USER.upper()}:"
        ),
    }

  # 2. Metadata questions: tables, views, triggers, procedures/functions/packages, columns
  if ("table" in tokens or "tables" in tokens) and (
      tokens
      & {
          "all",
          "show",
          "list",
          "what",
          "which",
          "count",
          "many",
          "name",
          "names",
          "exist",
          "have",
          "give",
      }
  ):
    return {
        "mode": "sql",
        "sql": (
            "SELECT table_name, num_rows, status FROM user_tables ORDER BY"
            " table_name"
        ),
        "explanation": "Tables in your database:",
    }

  if ("view" in tokens or "views" in tokens) and (
      tokens
      & {
          "all",
          "show",
          "list",
          "what",
          "which",
          "count",
          "many",
          "name",
          "names",
          "exist",
          "have",
          "give",
      }
  ):
    return {
        "mode": "sql",
        "sql": (
            "SELECT view_name, text_length, read_only FROM user_views ORDER BY"
            " view_name"
        ),
        "explanation": "Views in your database:",
    }

  if "trigger" in tokens or "triggers" in tokens:
    return {
        "mode": "sql",
        "sql": (
            "SELECT trigger_name, trigger_type, triggering_event, table_name,"
            " status FROM user_triggers ORDER BY trigger_name"
        ),
        "explanation": "Triggers in your database:",
    }

  if tokens & {
      "procedure",
      "procedures",
      "function",
      "functions",
      "package",
      "packages",
  }:
    return {
        "mode": "sql",
        "sql": (
            "SELECT object_name, procedure_name, object_type FROM"
            " user_procedures ORDER BY object_name, procedure_name"
        ),
        "explanation": (
            "Procedures, functions, and packages in your database:"
        ),
    }

  if "column" in tokens or "columns" in tokens:
    target_obj = find_mentioned_object(tokens, q_lower, catalog)
    if target_obj:
      return {
          "mode": "sql",
          "sql": (
              "SELECT column_id, column_name, data_type, nullable FROM"
              f" user_tab_columns WHERE table_name = '{target_obj}' ORDER BY"
              " column_id"
          ),
          "explanation": f"Columns in {target_obj}:",
      }
    return {
        "mode": "sql",
        "sql": (
            "SELECT table_name, column_name, data_type, nullable FROM"
            " user_tab_columns ORDER BY table_name, column_id FETCH FIRST 60"
            " ROWS ONLY"
        ),
        "explanation": "Columns in your database:",
    }

  # 3. Year-specific queries (e.g., "average enrollment in 2023", "enrollment in 1995")
  m_year = re.search(r"\b(19\d{2}|20\d{2})\b", q_lower)
  if m_year:
    yr = m_year.group(1)
    # Check if the year exists in ACADEMIC_YEARS
    year_exists = any(yr in str(y) for y in catalog["years"])
    if not year_exists:
      return {"mode": "not_found", "explanation": "Not found in database."}

    if any(
        w in tokens
        for w in [
            "enroll",
            "enrolled",
            "enrollment",
            "student",
            "students",
            "avg",
            "average",
            "mean",
        ]
    ):
      return {
          "mode": "sql",
          "sql": (
              f"SELECT y.year_label, ROUND(AVG(e.enrolled_students), 2) AS"
              " avg_enrollment, SUM(e.enrolled_students) AS total_enrollment,"
              " COUNT(*) AS record_count FROM enrollments e JOIN"
              " academic_years y ON e.year_id = y.year_id WHERE"
              f" TO_CHAR(y.year_label) LIKE '%{yr}%' GROUP BY y.year_label"
          ),
          "explanation": f"Enrollment statistics for {yr}:",
      }

  # 4. Aggregation / metric questions across enrollment, textbooks, alerts, or forecasts
  agg_func = None
  if tokens & {"avg", "average", "mean"}:
    agg_func = "AVG"
  elif tokens & {"sum", "total"}:
    agg_func = "SUM"
  elif tokens & {"max", "highest", "maximum", "most", "top"}:
    agg_func = "MAX"
  elif tokens & {"min", "lowest", "minimum", "least"}:
    agg_func = "MIN"

  if agg_func and any(
      w in tokens
      for w in [
          "enroll",
          "enrolled",
          "enrollment",
          "student",
          "students",
          "attendance",
          "dropout",
      ]
  ):
    col_expr = (
        "attendance_rate"
        if "attendance" in tokens
        else ("dropout_count" if "dropout" in tokens else "enrolled_students")
    )
    return {
        "mode": "sql",
        "sql": (
            f"SELECT ROUND({agg_func}({col_expr}), 2) AS {agg_func.lower()}_{col_expr},"
            f" COUNT(*) AS total_records FROM enrollments"
        ),
        "explanation": f"{agg_func} of {col_expr} across enrollments:",
    }

  if agg_func and any(
      w in tokens for w in ["shortfall", "book", "books", "textbook", "textbooks"]
  ):
    return {
        "mode": "sql",
        "sql": (
            f"SELECT ROUND({agg_func}(textbook_shortfall), 2) AS"
            f" {agg_func.lower()}_shortfall FROM vw_resource_alerts_summary"
        ),
        "explanation": f"{agg_func} textbook shortfall from views:",
    }

  if agg_func and any(
      w in tokens for w in ["budget", "adjustment", "alert", "alerts"]
  ):
    return {
        "mode": "sql",
        "sql": (
            f"SELECT ROUND({agg_func}(total_budget_adjustment), 2) AS"
            f" {agg_func.lower()}_budget_adjustment, SUM(alert_count) AS"
            " total_alerts FROM vw_resource_alerts_summary"
        ),
        "explanation": f"{agg_func} budget adjustment and alerts:",
    }

  # 5. Direct requests to view/show rows of a table or view
  if tokens & {
      "show",
      "list",
      "view",
      "display",
      "get",
      "fetch",
      "see",
      "give",
      "print",
      "data",
  }:
    target_obj = find_mentioned_object(tokens, q_lower, catalog)
    if target_obj:
      return {
          "mode": "sql",
          "sql": f"SELECT * FROM {target_obj} FETCH FIRST 25 ROWS ONLY",
          "explanation": f"Data from {target_obj}:",
      }

  return None


def generate_sql_with_ollama(question: str, catalog: dict):
  """Optional AI SQL generator when local Ollama is running."""
  schema_lines = []
  for obj in sorted(list(catalog["tables"]) + list(catalog["views"])):
    cols = ", ".join(f"{c} ({t})" for c, t in catalog["columns"].get(obj, []))
    schema_lines.append(f"- {obj}: {cols}")
  schema_text = "\n".join(schema_lines)

  system_prompt = (
      "You are an Oracle 21c SQL assistant for a read-only database.\n"
      "Translate the user's question into a single Oracle SELECT statement"
      " using ONLY the schema below or USER_TABLES / USER_VIEWS /"
      " USER_TAB_COLUMNS / USER_TRIGGERS / USER_PROCEDURES.\n"
      "Return JSON: {\"sql\": \"...\", \"explanation\": \"...\"}.\n"
      "If the question asks for something not in this schema or data, return"
      " {\"sql\": \"NOT_FOUND\", \"explanation\": \"Not found in database.\"}.\n"
      "Never generate INSERT, UPDATE, DELETE, DROP, ALTER, or PL/SQL.\n\n"
      f"SCHEMA:\n{schema_text}"
  )

  payload = json.dumps({
      "model": OLLAMA_MODEL,
      "messages": [
          {"role": "system", "content": system_prompt},
          {"role": "user", "content": question},
      ],
      "stream": False,
      "format": "json",
      "options": {"temperature": 0},
  }).encode("utf-8")

  req = urllib.request.Request(
      OLLAMA_URL,
      data=payload,
      headers={"Content-Type": "application/json"},
      method="POST",
  )
  with urllib.request.urlopen(req, timeout=15) as resp:
    data = json.loads(resp.read().decode("utf-8"))
    parsed = json.loads(data.get("message", {}).get("content", "{}"))
    return parsed.get("sql", "").strip(), parsed.get("explanation", "").strip()


def answer_database_question(question: str) -> dict:
  catalog = get_schema_catalog()
  plan = smart_natural_language_router(question, catalog)

  if plan and plan.get("mode") == "not_found":
    return {
        "answer": "Not found in database.",
        "sql": "",
        "columns": [],
        "rows": [],
        "source": "Read-Only Database Check",
    }

  if plan and plan.get("mode") == "db_row_counts":
    total, breakdown = count_all_table_rows(
        catalog["tables"], catalog["allowed_objects"]
    )
    rows = [[tbl, str(cnt)] for tbl, cnt in breakdown] + [
        ["TOTAL_ALL_TABLES", str(total)]
    ]
    return {
        "answer": (
            f"There are {total} total rows across {len(breakdown)} tables in"
            f" {DB_USER.upper()}:"
        ),
        "sql": "SELECT COUNT(*) FROM <each table in USER_TABLES>",
        "columns": ["TABLE_NAME", "ROW_COUNT"],
        "rows": rows,
        "source": "Live Read-Only Oracle Row Counts",
    }

  sql = plan.get("sql") if plan else None
  explanation = plan.get("explanation") if plan else None
  source = "Smart Read-Only Query Engine"

  if not sql:
    try:
      sql, explanation = generate_sql_with_ollama(question, catalog)
      source = f"Ollama ({OLLAMA_MODEL}) -> Read-Only Oracle Query"
    except Exception:
      return {
          "answer": "Not found in database.",
          "sql": "",
          "columns": [],
          "rows": [],
          "source": "Read-Only Database Check",
      }

  if not sql or sql.upper() == "NOT_FOUND":
    return {
        "answer": "Not found in database.",
        "sql": "",
        "columns": [],
        "rows": [],
        "source": source,
    }

  try:
    cols, rows, raw_rows = execute_readonly_sql(sql, catalog["allowed_objects"])
  except Exception:
    return {
        "answer": "Not found in database.",
        "sql": sql,
        "columns": [],
        "rows": [],
        "source": source,
    }

  if not has_meaningful_data(raw_rows):
    return {
        "answer": "Not found in database.",
        "sql": sql,
        "columns": [],
        "rows": [],
        "source": source,
    }

  return {
      "answer": explanation or f"Found {len(rows)} matching row(s):",
      "sql": sql,
      "columns": cols,
      "rows": rows,
      "source": source,
  }


HTML_PAGE = """<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <title>Ask Your System — Database Chat Box</title>
  <style>
    body { font-family: Segoe UI, Arial, sans-serif; background: #eef2f6; margin: 0; display: flex; justify-content: center; }
    .container { width: 100%; max-width: 980px; margin: 20px; background: #fff; border-radius: 12px; box-shadow: 0 4px 20px rgba(0,0,0,0.08); display: flex; flex-direction: column; height: 90vh; }
    .header { padding: 16px 22px; background: #0f172a; color: #fff; border-radius: 12px 12px 0 0; }
    .header h2 { margin: 0 0 4px 0; font-size: 18px; }
    .header small { color: #94a3b8; }
    .suggestions { padding: 10px 18px; background: #f8fafc; border-bottom: 1px solid #e2e8f0; display: flex; gap: 8px; flex-wrap: wrap; }
    .chip { background: #e2e8f0; color: #0f172a; border: none; padding: 6px 11px; border-radius: 16px; font-size: 12px; font-weight: 500; cursor: pointer; }
    .chip:hover { background: #cbd5e1; }
    .messages { flex: 1; padding: 18px; overflow-y: auto; display: flex; flex-direction: column; gap: 14px; }
    .msg { max-width: 94%; padding: 12px 15px; border-radius: 10px; line-height: 1.45; font-size: 14px; }
    .user { align-self: flex-end; background: #1d4ed8; color: #fff; white-space: pre-wrap; }
    .bot { align-self: flex-start; background: #f8fafc; color: #0f172a; border: 1px solid #e2e8f0; width: 100%; box-sizing: border-box; }
    .bot-text { white-space: pre-wrap; font-weight: 500; }
    .sql-box { margin-top: 6px; padding: 6px 9px; background: #0f172a; color: #e2e8f0; border-radius: 6px; font-family: Consolas, monospace; font-size: 11.5px; overflow-x: auto; }
    .table-wrap { overflow-x: auto; margin-top: 8px; border-radius: 6px; border: 1px solid #cbd5e1; max-height: 320px; }
    table { width: 100%; border-collapse: collapse; font-size: 12.5px; background: #fff; }
    th { background: #1e293b; color: #fff; text-align: left; padding: 8px 10px; position: sticky; top: 0; white-space: nowrap; }
    td { padding: 7px 10px; border-bottom: 1px solid #e2e8f0; }
    tr:nth-child(even) td { background: #f8fafc; }
    .badge { display: block; font-size: 11px; color: #64748b; margin-top: 8px; }
    .input-row { display: flex; padding: 14px; border-top: 1px solid #e2e8f0; gap: 10px; background: #fff; border-radius: 0 0 12px 12px; }
    input { flex: 1; padding: 11px 14px; border: 1px solid #cbd5e1; border-radius: 8px; font-size: 14px; }
    button.send { background: #1d4ed8; color: #fff; border: none; padding: 0 22px; border-radius: 8px; font-weight: 600; cursor: pointer; }
    button.send:disabled { opacity: 0.6; }
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <h2>Ask Your System — Full Read-Only Database Chat Box</h2>
      <small>Ask naturally in your own words • Shows tables, counts, stats, triggers, procedures • Read-only</small>
    </div>
    <div class="suggestions">
      <button class="chip" onclick="askSample('How many rows in database?')">How many rows in database?</button>
      <button class="chip" onclick="askSample('Show me all tables')">Show me all tables</button>
      <button class="chip" onclick="askSample('Show me all views')">Show me all views</button>
      <button class="chip" onclick="askSample('Show triggers')">Show triggers</button>
      <button class="chip" onclick="askSample('Show procedures')">Show procedures</button>
      <button class="chip" onclick="askSample('What was the average enrollment in 2023?')">Avg enrollment in 2023</button>
      <button class="chip" onclick="askSample('What was the average enrollment in 1995?')">Missing data (1995)</button>
    </div>
    <div class="messages" id="chat">
      <div class="msg bot"><div class="bot-text">Ask anything about your database in your own words. If it exists in your database, I'll show the answer and table; if not, I'll reply "Not found in database."</div></div>
    </div>
    <form class="input-row" onsubmit="sendMessage(event)">
      <input id="question" type="text" placeholder="Ask anything in your own words..." autocomplete="off" required />
      <button class="send" id="sendBtn" type="submit">Send</button>
    </form>
  </div>
  <script>
    const chat = document.getElementById('chat');
    const input = document.getElementById('question');
    const btn = document.getElementById('sendBtn');

    function appendUser(text) {
      const div = document.createElement('div');
      div.className = 'msg user';
      div.textContent = text;
      chat.appendChild(div);
      chat.scrollTop = chat.scrollHeight;
    }

    function appendBot(data) {
      const div = document.createElement('div');
      div.className = 'msg bot';

      const textEl = document.createElement('div');
      textEl.className = 'bot-text';
      textEl.textContent = data.answer || data.error || '';
      div.appendChild(textEl);

      if (data.sql) {
        const sqlEl = document.createElement('div');
        sqlEl.className = 'sql-box';
        sqlEl.textContent = 'SQL: ' + data.sql;
        div.appendChild(sqlEl);
      }

      if (data.columns && data.columns.length > 0) {
        const wrap = document.createElement('div');
        wrap.className = 'table-wrap';
        const tbl = document.createElement('table');

        const thead = document.createElement('thead');
        const trH = document.createElement('tr');
        data.columns.forEach(c => {
          const th = document.createElement('th');
          th.textContent = c;
          trH.appendChild(th);
        });
        thead.appendChild(trH);
        tbl.appendChild(thead);

        const tbody = document.createElement('tbody');
        (data.rows || []).forEach(r => {
          const tr = document.createElement('tr');
          r.forEach(val => {
            const td = document.createElement('td');
            td.textContent = val;
            tr.appendChild(td);
          });
          tbody.appendChild(tr);
        });
        tbl.appendChild(tbody);
        wrap.appendChild(tbl);
        div.appendChild(wrap);
      }

      if (data.source) {
        const badge = document.createElement('span');
        badge.className = 'badge';
        badge.textContent = 'Source: ' + data.source;
        div.appendChild(badge);
      }

      chat.appendChild(div);
      chat.scrollTop = chat.scrollHeight;
    }

    function askSample(q) {
      input.value = q;
      sendMessage(new Event('submit'));
    }

    async function sendMessage(e) {
      e.preventDefault();
      const q = input.value.trim();
      if (!q) return;
      appendUser(q);
      input.value = '';
      btn.disabled = true;

      try {
        const res = await fetch('/ask', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ question: q })
        });
        const data = await res.json();
        appendBot(data);
      } catch (err) {
        appendBot({ error: 'Connection error: ' + err.message });
      } finally {
        btn.disabled = false;
        input.focus();
      }
    }
  </script>
</body>
</html>
"""


class ChatHandler(BaseHTTPRequestHandler):

  def do_GET(self):
    if self.path == "/":
      self.send_response(200)
      self.send_header("Content-Type", "text/html; charset=utf-8")
      self.end_headers()
      self.wfile.write(HTML_PAGE.encode("utf-8"))
    else:
      self.send_response(404)
      self.end_headers()

  def do_POST(self):
    if self.path == "/ask":
      length = int(self.headers.get("Content-Length", 0))
      body = json.loads(self.rfile.read(length).decode("utf-8"))
      question = body.get("question", "").strip()
      try:
        result = answer_database_question(question)
        payload = json.dumps(result).encode("utf-8")
        self.send_response(200)
      except Exception as ex:
        payload = json.dumps({"error": str(ex)}).encode("utf-8")
        self.send_response(500)

      self.send_header("Content-Type", "application/json")
      self.end_headers()
      self.wfile.write(payload)

  def log_message(self, format, *args):
    pass


if __name__ == "__main__":
  url = f"http://{HOST}:{PORT}"
  print(f"Starting Full Database Read-Only Chat at {url} (Ctrl+C to stop)")
  webbrowser.open(url)
  HTTPServer((HOST, PORT), ChatHandler).serve_forever()