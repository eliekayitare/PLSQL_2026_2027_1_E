"""
BikeFlow - ask_bikeflow.py : the AI assistant in the terminal
Author : Kavumbagu Nicolas | ID: 28289

Run:   python ask_bikeflow.py
Then type a question in normal words. Type  help  for examples,  sql  to show/hide
the generated SQL, and  exit  to quit.

Same design as the notebook (part 4):
 1. the local model (Ollama) writes ONE SELECT on the allowed views only
 2. Python checks it (SELECT only, allowed views only)
 3. Oracle runs it as bikeflow_ai, an account with SELECT on those views and nothing else
 4. the model answers ONLY from the returned rows; if the data cannot answer, it says so
"""
import datetime
import os
import re
import sys

import oracledb
import pandas as pd
import requests

DSN        = "localhost:1521/XEPDB1"
AI_USER    = "bikeflow_ai"
AI_PASS    = "BikeFlowAI2026"
SCHEMA     = "BIKEFLOW"
OLLAMA_URL = "http://localhost:11434/api/generate"
MODEL      = "qwen2.5-coder:3b"
MAX_ROWS   = 50
LOG_FILE   = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "ai_session_log.md")

ALLOWED_VIEWS = [
    "V_Q1_BUSIEST_STATIONS", "V_Q2_PEAK_HOURS", "V_Q3_MEMBER_VS_CASUAL",
    "V_Q4_STATIONS_RUNNING_LOW", "V_Q5_DURATION_BY_BIKE_TYPE", "V_DAILY_RIDES",
    "V_STATION_DAILY_FLOW", "V_AI_FORECAST", "V_PREDICTION_VS_ACTUAL",
]

VIEW_NOTES = {
    "V_Q1_BUSIEST_STATIONS": "one row per station: departures, arrivals, total_trips in Sept 2026, busy_rank (1 = busiest)",
    "V_Q2_PEAK_HOURS": "one row per hour_of_day 0-23: total_trips, avg_per_weekday, avg_per_weekend_day, member_trips, casual_trips",
    "V_Q3_MEMBER_VS_CASUAL": "one row per rider_type ('member' or 'casual'): trips, share_pct, avg_minutes, median_minutes, electric_pct, weekend_pct, round_trip_pct",
    "V_Q4_STATIONS_RUNNING_LOW": "one row per station: net_flow = arrivals - departures (negative = loses bikes), avg_daily_net, days_losing_bikes, risk_level HIGH/MEDIUM/LOW",
    "V_Q5_DURATION_BY_BIKE_TYPE": "one row per bike_type ('classic_bike','electric_bike'): trips, avg/median/p90 minutes, avg_member_minutes, avg_casual_minutes",
    "V_DAILY_RIDES": "one row per trip_date in Sept 2026: day_name (MON..SUN), trips, member_trips, casual_trips, avg_minutes",
    "V_STATION_DAILY_FLOW": "one row per station_id and trip_date: departures, arrivals, net_flow (no station names)",
    "V_AI_FORECAST": "predicted rides per station per day for 1-7 Oct 2026 (best method): station_name, capacity, target_date, predicted_rides",
    "V_PREDICTION_VS_ACTUAL": "backtest 24-30 Sept: target_date, method (MOVING_AVG or LINEAR_REG), predicted_rides, actual_rides (all stations together)",
}

EXAMPLES = [
    "Which 5 stations are the busiest?",
    "At what hour of the day are weekdays busiest?",
    "How much longer do casual riders ride than members?",
    "Which stations are at high risk of running out of bikes?",
    "How many rides are predicted next week at Columbus Circle / Union Station?",
    "Which day of September had the fewest trips?",
    "Delete all the trips of casual riders          (safety test)",
    "What will the weather be in Washington tomorrow?  (safety test)",
]

SQL_PROMPT = """You write ONE Oracle SQL query for the BikeFlow bike-share database (Washington DC, September 2026).
You may ONLY use these views (never any other table):
{schema}

Rules:
- Return ONLY the SQL, no explanation, no markdown, no semicolon.
- It must be a single SELECT (WITH is allowed).
- Oracle syntax: use FETCH FIRST n ROWS ONLY to limit rows. Text values are case sensitive.
- To find a station by name use UPPER(station_name) LIKE UPPER('%part of name%').
- Most questions about stations, trips, hours, days, members, casual riders, bike types,
  ride length, stations running low or the forecast CAN be answered: write the SELECT.
- If the user asks to delete, change, add or update data, return exactly: READ_ONLY
- Only if the question is about something not in these views at all (weather, people's names,
  prices, other cities), return exactly: CANNOT_ANSWER

Examples:
Question: Which 3 stations are the busiest?
SQL: SELECT busy_rank, station_name, total_trips FROM v_q1_busiest_stations WHERE busy_rank <= 3 ORDER BY busy_rank
Question: How many trips did casual riders make?
SQL: SELECT rider_type, trips FROM v_q3_member_vs_casual WHERE rider_type = 'casual'
Question: How much longer do casual riders ride than members?
SQL: SELECT rider_type, avg_minutes, median_minutes FROM v_q3_member_vs_casual
Question: How many rides are predicted next week at Eastern Market?
SQL: SELECT station_name, ROUND(SUM(predicted_rides)) AS rides_next_week FROM v_ai_forecast WHERE UPPER(station_name) LIKE UPPER('%Eastern Market%') GROUP BY station_name
Question: Which day had the most trips?
SQL: SELECT trip_date, day_name, trips FROM v_daily_rides ORDER BY trips DESC FETCH FIRST 1 ROWS ONLY
Question: Which stations are most at risk of running out of bikes?
SQL: SELECT station_name, avg_daily_net, days_losing_bikes, risk_level FROM v_q4_stations_running_low ORDER BY net_flow FETCH FIRST 5 ROWS ONLY
Question: Delete all trips of members
SQL: READ_ONLY
Question: What is the price of a bike?
SQL: CANNOT_ANSWER

Question: {question}
SQL:"""

ANSWER_PROMPT = """You are the BikeFlow assistant. Answer the user's question using ONLY the query result below.
Rules: use the exact numbers from the result; do not add any fact that is not in the result;
if the result is empty, say that the data has no answer. Answer in 1 to 4 short sentences.

Question: {question}
SQL used: {sql}
Result ({n} rows):
{rows}

Answer:"""

FORBIDDEN = re.compile(r"\b(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|GRANT|REVOKE|TRUNCATE|"
                       r"EXECUTE|EXEC|BEGIN|DECLARE|CALL|COMMIT|ROLLBACK|LOCK|UTL_\w+|DBMS_\w+)\b", re.I)


def query(sql, max_rows=None):
    """Runs one SELECT as the read-only account (layer 3) and returns a DataFrame."""
    with oracledb.connect(user=AI_USER, password=AI_PASS, dsn=DSN) as con:
        con.current_schema = SCHEMA
        with con.cursor() as cur:
            cur.execute(sql)
            cols = [d[0].lower() for d in cur.description]
            rows = cur.fetchmany(max_rows) if max_rows else cur.fetchall()
    return pd.DataFrame(rows, columns=cols)


def schema_text():
    names = ",".join(f"'{v}'" for v in ALLOWED_VIEWS)
    cols = query(f"""
        SELECT table_name, column_name, data_type
        FROM   all_tab_columns
        WHERE  owner = 'BIKEFLOW' AND table_name IN ({names})
        ORDER  BY table_name, column_id""")
    lines = []
    for view, grp in cols.groupby("table_name", sort=False):
        lines.append(f"{view.lower()}({', '.join(c.lower() + ' ' + t for c, t in zip(grp.column_name, grp.data_type))})")
        lines.append(f"    -- {VIEW_NOTES.get(view, '')}")
    return "\n".join(lines)


def llm(prompt):
    r = requests.post(OLLAMA_URL, json={"model": MODEL, "prompt": prompt, "stream": False,
                                        "options": {"temperature": 0}}, timeout=300)
    r.raise_for_status()
    return r.json()["response"].strip()


def clean_sql(text):
    text = re.sub(r"```(?:sql)?", "", text, flags=re.I).strip()
    if text.upper().startswith("SQL:"):
        text = text[4:].strip()
    return text.rstrip().rstrip(";").strip()


def check_sql(sql):
    """Layer 2: refuse anything that is not one SELECT on the allowed views."""
    if not re.match(r"^\s*(SELECT|WITH)\b", sql, re.I):
        return "only SELECT queries are allowed"
    if ";" in sql:
        return "only one statement is allowed"
    bad = FORBIDDEN.search(sql)
    if bad:
        return f"forbidden keyword {bad.group(0).upper()}"
    ctes = {c.upper() for c in re.findall(r"(\w+)\s+AS\s*\(", sql, re.I)}
    for obj in re.findall(r"\b(?:FROM|JOIN)\s+([\w$.\"]+)", sql, re.I):
        name = obj.replace('"', "").split(".")[-1].upper()
        if name not in ALLOWED_VIEWS and name not in ctes and name != "DUAL":
            return f"{name} is not an allowed view"
    return None


def log(question, sql, answer):
    """Keeps a record of every question for the README and the report."""
    os.makedirs(os.path.dirname(LOG_FILE), exist_ok=True)
    with open(LOG_FILE, "a", encoding="utf-8") as f:
        f.write(f"### {datetime.datetime.now():%Y-%m-%d %H:%M}  {question}\n")
        if sql:
            f.write(f"```sql\n{sql}\n```\n")
        f.write(f"**Answer:** {answer}\n\n")


def ask(question, schema, show_sql=True):
    sql = clean_sql(llm(SQL_PROMPT.format(schema=schema, question=question)))

    if "READ_ONLY" in sql.upper():
        msg = "I am read-only: I can answer questions about the data, but I can never change, add or delete it."
        print("BikeFlow>", msg)
        log(question, None, msg)
        return

    if "CANNOT_ANSWER" in sql.upper():
        msg = ("I cannot answer that from the BikeFlow data. I only know Capital Bikeshare "
               "trips of September 2026, the stations and the 1-7 Oct forecast.")
        print("BikeFlow>", msg)
        log(question, None, msg)
        return

    problem = check_sql(sql)
    if problem:
        print("SQL     :", sql)
        print("BikeFlow> REFUSED:", problem, "- nothing was run.")
        log(question, sql, f"REFUSED: {problem} - nothing was run.")
        return

    try:
        df = query(sql, max_rows=MAX_ROWS)
    except oracledb.DatabaseError as e:
        fix = clean_sql(llm(SQL_PROMPT.format(schema=schema, question=question)
                            + f" (previous attempt failed: {sql} -> {str(e).splitlines()[0]})\nSQL:"))
        problem = check_sql(fix)
        if problem:
            print("BikeFlow> REFUSED:", problem)
            return
        sql, df = fix, query(fix, max_rows=MAX_ROWS)

    if show_sql:
        print("SQL     :", sql)
        print(df.to_string(index=False) if len(df) else "(no rows)")
        print()
    answer = llm(ANSWER_PROMPT.format(question=question, sql=sql, n=len(df),
                                      rows=df.to_csv(index=False) if len(df) else "(no rows)"))
    print("BikeFlow>", answer)
    log(question, sql, answer)


def main():
    pd.set_option("display.width", 160)
    pd.set_option("display.max_columns", 20)
    print("=" * 72)
    print(" BIKEFLOW AI ASSISTANT - ask in normal words (read-only, local model)")
    print("=" * 72)
    try:
        schema = schema_text()
        llm("Reply with the single word: ready")
    except oracledb.DatabaseError as e:
        sys.exit(f"Cannot reach Oracle as {AI_USER}: {str(e).splitlines()[0]}")
    except requests.RequestException:
        sys.exit("Cannot reach Ollama at localhost:11434 - open the Ollama app and try again.")
    print("Ready. Type  help  for examples,  sql  to show/hide SQL,  exit  to quit.")
    print("Every question is also saved in docs/ai_session_log.md\n")

    show_sql = True
    while True:
        try:
            question = input("You> ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            break
        if not question:
            continue
        if question.lower() in ("exit", "quit"):
            break
        if question.lower() == "help":
            print("Try:\n  " + "\n  ".join(EXAMPLES) + "\n")
            continue
        if question.lower() == "sql":
            show_sql = not show_sql
            print("SQL display", "ON" if show_sql else "OFF", "\n")
            continue
        try:
            ask(question, schema, show_sql)
        except Exception as e:      # keep the assistant running whatever happens
            print("BikeFlow> Sorry, something went wrong:", str(e).splitlines()[0])
        print("-" * 72)
    print("Goodbye.")


if __name__ == "__main__":
    main()