# Final Project | Phase 15 : ask_system
# Author : Keza Edwina | ID: 28073
# Project: Global Earthquake Monitoring and Alert System
#
# A user types a question in normal words. The program reads a few
# database views with a READ-ONLY user (quake_ai) and puts the results in
# the prompt. A free local model (Ollama, llama3.2) answers using ONLY
# that data. The model never writes SQL and never changes data.

import getpass
import json
import urllib.request
from datetime import datetime

import oracledb

MODEL = "llama3.2"
OLLAMA_URL = "http://localhost:11434/api/chat"

# Views the assistant is allowed to read (the database user has SELECT on these only)
SECTIONS = [
    ("Overview of the system",
     "SELECT * FROM quake_owner.v_ai_overview"),
    ("Top 15 regions by number of earthquakes (each region is a 10 by 10 degree grid cell)",
     "SELECT * FROM quake_owner.v_q1_top_regions ORDER BY total_events DESC FETCH FIRST 15 ROWS ONLY"),
    ("Earthquakes per decade",
     "SELECT * FROM quake_owner.v_q2_events_per_decade ORDER BY decade"),
    ("Depth by magnitude band (band 4 means magnitude 4.0 to 4.9)",
     "SELECT * FROM quake_owner.v_q3_depth_vs_magnitude ORDER BY magnitude_band"),
    ("The 10 busiest years",
     "SELECT * FROM quake_owner.v_q4_activity_by_year ORDER BY total_events DESC FETCH FIRST 10 ROWS ONLY"),
    ("Earthquakes by month of the year (all years together)",
     "SELECT * FROM quake_owner.v_q4_activity_by_month ORDER BY event_month"),
    ("Regions expected to be above normal in May 2026 (warnings)",
     "SELECT * FROM quake_owner.v_q5_region_warnings ORDER BY ratio DESC"),
    ("The 20 strongest earthquakes",
     "SELECT * FROM quake_owner.v_ai_largest_events"),
    ("Latest alerts",
     "SELECT * FROM quake_owner.v_ai_alerts"),
]

SYSTEM_RULES = """You are the assistant of the Global Earthquake Monitoring and Alert System.
Rules:
1. Answer ONLY with facts found in the DATA below.
2. If the answer is not in the DATA, reply exactly: I don't have that information in the system data.
3. Never guess, never use outside knowledge, never invent numbers, names or dates.
4. You cannot change any data. If you are asked to add, change or delete something, say that you can only read data.
5. Regions are 10 by 10 degree grid cells named like LAT 0 TO 10 / LON 120 TO 130.
6. Warnings are forecasts of earthquake activity per region, not predictions of a specific earthquake.
7. Keep the answer short (1 to 4 sentences) and quote the numbers from the DATA."""


def clean(value):
    """Turn a database value into plain text."""
    if value is None:
        return "-"
    if isinstance(value, datetime):
        return value.strftime("%Y-%m-%d")
    return str(value)


def load_context(conn):
    """Read the allowed views and turn them into text for the prompt."""
    parts = []
    cur = conn.cursor()
    for title, sql in SECTIONS:
        cur.execute(sql)
        columns = [d[0].lower() for d in cur.description]
        rows = cur.fetchall()
        lines = [" | ".join(columns)]
        for row in rows:
            lines.append(" | ".join(clean(v) for v in row))
        if not rows:
            lines.append("(no rows)")
        parts.append("## " + title + "\n" + "\n".join(lines))
    cur.close()
    return "\n\n".join(parts)


def ask_model(messages):
    """Send the messages to the local Ollama model and return its answer."""
    body = json.dumps({
        "model": MODEL,
        "messages": messages,
        "stream": False,
        "options": {"temperature": 0, "num_ctx": 8192},
    }).encode("utf-8")
    request = urllib.request.Request(
        OLLAMA_URL, data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=300) as reply:
        return json.loads(reply.read())["message"]["content"].strip()


def answer_question(question, context):
    messages = [
        {"role": "system", "content": SYSTEM_RULES + "\n\nDATA:\n" + context},
        {"role": "user", "content": question},
    ]
    return ask_model(messages)


def main():
    pwd = getpass.getpass("quake_ai password (nothing shows while you type): ")
    conn = oracledb.connect(user="quake_ai", password=pwd, dsn="localhost:1521/XEPDB1")
    print("Connected as the read-only user quake_ai.")
    print("Ask a question about the earthquake system. Type exit to stop.")

    while True:
        question = input("\nYour question: ").strip()
        if question.lower() in ("exit", "quit"):
            break
        if not question:
            continue
        try:
            context = load_context(conn)          # fresh data for every question
            print("\nAnswer:", answer_question(question, context))
        except Exception as error:
            print("The assistant could not answer:", error)

    conn.close()
    print("Goodbye.")


if __name__ == "__main__":
    main()