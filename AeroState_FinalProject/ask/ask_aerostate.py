"""
AeroState: ask_aerostate.py  --  "Ask your system" (requirement 9)

You type a question in the Terminal and the system answers.

HOW IT WORKS (and why it cannot invent facts)
  1. It logs in to Oracle as AEROSTATE_AI, an account that can SELECT from
     eight views and nothing else (see sql/01_schema/25_ai_user.sql).
  2. For every question it reads ALL rows of those views. The list of views is
     fixed in this file, so no user text ever becomes SQL.
  3. It sends the rows and the question to Claude (through the Claude Code
     command "claude -p", which uses your Claude plan, so no API key is needed).
  4. Claude is given no tools, and rules that tell it to answer ONLY from the
     rows and otherwise say it cannot answer.

SETUP (once):   pip install oracledb      and   claude   signed in with your plan
RUN:            python ask_aerostate.py   (type "exit" to quit)
The password of AEROSTATE_AI is asked at start-up, or read from the
environment variable AEROSTATE_AI_PASSWORD. It is never written in this file.
"""
import getpass
import os
import shutil
import subprocess
import sys
import tempfile

import oracledb

# The listener listens on 192.168.56.1 (not localhost). Port 1521, service xepdb1.
DSN = "192.168.56.1:1521/xepdb1"
DB_USER = "AEROSTATE_AI"
# The views belong to the AEROSTATE schema; AEROSTATE_AI must name the owner to read them.
SCHEMA = "AEROSTATE"

# The ONLY objects this script reads. All are views.
VIEWS = [
    "v_q1_worst_routes",        # Q1: routes with the highest average departure delay
    "v_q2_delay_by_hour",       # Q2: delays by scheduled hour
    "v_q2_delay_by_weekday",    # Q2: delays by day of the week
    "v_q3_delay_causes",        # Q3: share of delay minutes by cause
    "v_q4_carrier_ontime",      # Q4: on-time and cancellation rate per carrier
    "v_q5_daily_network_rate",  # Q5: network delay rate per day
    "v_forecast_accuracy",      # Q5: error of the two forecast methods
    "v_forecast_next",          # Q5: forecast of the coming days
]

# Rules given to Claude. This is what keeps the answers honest.
SYSTEM_RULES = """You are the question-answering assistant of AeroState, a flight delay database.
You receive data tables (one per database view) followed by a QUESTION.

Rules:
1. Answer ONLY with facts found in the data tables. Never use outside knowledge and never guess.
2. If the tables do not contain the answer, reply exactly: I cannot answer that from the AeroState views.
3. Quote the real numbers from the tables and name the view you used.
4. Never invent a route, carrier, number or date. Do not calculate anything that is not obvious from the rows.
5. Context you may state: the data is US flights of January 2025 only. A flight is "delayed" when it
   arrives 15 or more minutes late. Forecast dates are the days after the last day of data.
6. Be short: at most four sentences. Reply in the language of the question."""

# Short instruction on the command line; the data and the question go through stdin
# (a Windows command line is too short for 100+ rows of data).
TASK = "Answer the QUESTION at the end of the input, using only the data tables above it."


def cell(value):
    """Turns one database value into plain text (dates without the time part)."""
    if value is None:
        return ""
    if hasattr(value, "strftime"):
        return value.strftime("%Y-%m-%d")
    return str(value)


def load_views(conn):
    """Reads every view completely and returns them as text tables."""
    parts = []
    with conn.cursor() as cur:
        for view in VIEWS:
            cur.execute("SELECT * FROM " + SCHEMA + "." + view)   # names come from the fixed list above
            header = " | ".join(c[0].lower() for c in cur.description)
            rows = [" | ".join(cell(v) for v in row) for row in cur.fetchall()]
            parts.append("### " + view + "\n" + header + "\n" + "\n".join(rows))
    return "\n\n".join(parts)


def ask_claude(claude_path, rules_file, data, question):
    """Sends data + question to Claude Code in print mode and returns its answer."""
    command = [
        claude_path, "-p", TASK,
        "--model", "haiku",               # small, fast model: enough to read small tables
        "--disallowedTools", "*",         # no tools at all: Claude cannot read files or run commands
        "--disable-slash-commands",
        "--no-session-persistence",       # nothing is saved between questions
        "--max-turns", "1",               # one answer, no agent loop
        "--system-prompt-file", rules_file,
    ]
    result = subprocess.run(command, input=data + "\n\n### QUESTION\n" + question,
                            capture_output=True, text=True, encoding="utf-8", timeout=180)
    if result.returncode != 0:
        return "Claude could not answer (exit code %d): %s" % (
            result.returncode, (result.stderr or result.stdout).strip())
    return result.stdout.strip()


def main():
    # Windows consoles may not show every character; replace instead of crashing
    sys.stdout.reconfigure(errors="replace")

    claude_path = shutil.which("claude")
    if not claude_path:
        print("The 'claude' command was not found. Install Claude Code and sign in first.")
        return

    password = os.environ.get("AEROSTATE_AI_PASSWORD") or getpass.getpass(DB_USER + " password: ")
    conn = oracledb.connect(user=DB_USER, password=password, dsn=DSN)

    # The rules are written to a temporary file because they contain characters
    # that a Windows command line would misread.
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
        f.write(SYSTEM_RULES)
        rules_file = f.name

    print("Connected as " + DB_USER + " (read-only, views only).")
    try:
        while True:
            question = input("\nAsk AeroState (type exit to quit): ").strip()
            if question.lower() in ("exit", "quit"):
                break
            if not question:
                continue
            print("\nThinking...\n")
            data = load_views(conn)       # re-read each time, so answers follow the latest data
            print(ask_claude(claude_path, rules_file, data, question))
    finally:
        conn.close()
        os.remove(rules_file)


if __name__ == "__main__":
    main()
