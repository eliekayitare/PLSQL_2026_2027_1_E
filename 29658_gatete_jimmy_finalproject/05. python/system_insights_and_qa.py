import json
import urllib.request
import matplotlib.pyplot as plt
import oracledb

DB_USER = "education"
DB_PASS = "AUCA2025"
DB_DSN = "localhost:1521/XEPDB1"
OLLAMA_URL = "http://localhost:11434/api/generate"
OLLAMA_MODEL = "llama3.2"  # Change to whichever free local Ollama model you have installed


def fetch_df_rows(sql: str, params: dict | None = None):
  with oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN) as conn:
    with conn.cursor() as cur:
      cur.execute(sql, params or {})
      cols = [d[0].lower() for d in cur.description]
      return [dict(zip(cols, row)) for row in cur.fetchall()]


def generate_charts_and_findings():
  # 1. Region enrollment chart
  reg_rows = fetch_df_rows("""
        SELECT region_name, SUM(total_enrolled) AS enrolled
        FROM vw_enrollment_trends
        GROUP BY region_name
        ORDER BY enrolled DESC
        FETCH FIRST 8 ROWS ONLY
    """)
  if reg_rows:
    plt.figure(figsize=(9, 4.5))
    plt.bar(
        [r["region_name"] for r in reg_rows],
        [r["enrolled"] for r in reg_rows],
    )
    plt.xticks(rotation=30, ha="right")
    plt.title("Top Regions by Enrollment")
    plt.ylabel("Enrolled Students")
    plt.tight_layout()
    plt.savefig("enrollment_by_region.png", dpi=150)
    plt.close()

  # 2. Textbook shortfall chart
  book_rows = fetch_df_rows("""
        SELECT school_name, SUM(textbook_shortfall) AS shortfall
        FROM vw_resource_alerts_summary
        WHERE textbook_shortfall > 0
        GROUP BY school_name
        ORDER BY shortfall DESC
        FETCH FIRST 8 ROWS ONLY
    """)
  if book_rows:
    plt.figure(figsize=(9, 4.5))
    plt.bar(
        [r["school_name"] for r in book_rows],
        [r["shortfall"] for r in book_rows],
    )
    plt.xticks(rotation=30, ha="right")
    plt.title("Top Schools by Textbook Shortfall")
    plt.ylabel("Books Short")
    plt.tight_layout()
    plt.savefig("textbook_shortfalls.png", dpi=150)
    plt.close()

  # 3. 2-Method Forecast Comparison chart
  fc_rows = fetch_df_rows("""
        SELECT year_label,
               ROUND(AVG(moving_avg_forecast), 2) AS avg_ma,
               ROUND(AVG(linear_regression_forecast), 2) AS avg_lr
        FROM vw_enrollment_forecast_2methods
        GROUP BY year_label
        ORDER BY year_label
    """)
  if fc_rows:
    years = [str(r["year_label"]) for r in fc_rows]
    ma_vals = [float(r["avg_ma"] or 0) for r in fc_rows]
    lr_vals = [float(r["avg_lr"] or 0) for r in fc_rows]
    plt.figure(figsize=(9, 4.5))
    plt.plot(years, ma_vals, marker="o", label="3-Period Moving Average")
    plt.plot(years, lr_vals, marker="s", label="Linear Regression")
    plt.title("2-Method Enrollment Forecast Comparison")
    plt.ylabel("Projected Enrollment")
    plt.legend()
    plt.tight_layout()
    plt.savefig("forecast_comparison.png", dpi=150)
    plt.close()

  # Print 3 concrete data findings
  snap = {
      r["metric_code"]: r["metric_value"]
      for r in fetch_df_rows(
          "SELECT metric_code, metric_value FROM vw_qa_executive_snapshot"
      )
  }
  print("=== 3 KEY FINDINGS FROM YOUR DATABASE ===")
  print(
      "1. Enrollment & Attendance: Total recorded enrollment is"
      f" {snap.get('TOTAL_ENROLLMENT', 'N/A')} with an average attendance rate"
      f" of {snap.get('AVG_ATTENDANCE', 'N/A')}."
  )
  print(
      "2. Resource & Alert Pressure: Total textbook shortfall stands at"
      f" {snap.get('TEXTBOOK_SHORTFALL', 'N/A')} books across"
      f" {snap.get('TOTAL_ALERTS', 'N/A')} logged alerts (budget adjustments:"
      f" {snap.get('BUDGET_ADJUSTMENTS', 'N/A')})."
  )
  print(
      "3. Forecast Divergence: Mean 3-period moving average forecast is"
      f" {snap.get('FORECAST_MA_MEAN', 'N/A')} vs. linear regression mean"
      f" {snap.get('FORECAST_LR_MEAN', 'N/A')}."
  )


def ask_system_readonly(question: str) -> str:
  """Answers strictly from read-only views; never modifies data or invents figures."""
  snapshot = fetch_df_rows("SELECT * FROM vw_qa_executive_snapshot")
  top_shortfalls = fetch_df_rows("""
        SELECT school_name, year_label, textbook_shortfall, alert_count
        FROM vw_resource_alerts_summary
        ORDER BY textbook_shortfall DESC, alert_count DESC
        FETCH FIRST 5 ROWS ONLY
    """)
  top_forecasts = fetch_df_rows("""
        SELECT school_name, grade_code, year_label, actual_enrolled,
               moving_avg_forecast, linear_regression_forecast
        FROM vw_enrollment_forecast_2methods
        ORDER BY linear_regression_forecast DESC
        FETCH FIRST 5 ROWS ONLY
    """)

  grounded_context = {
      "executive_snapshot": snapshot,
      "top_resource_alerts_and_shortfalls": top_shortfalls,
      "top_enrollment_forecasts": top_forecasts,
  }

  prompt = (
      "You are a read-only database assistant for the National Public Education"
      " Enrollment System.\n"
      "Answer the user's question using ONLY the JSON data provided below. Do"
      " NOT invent numbers or external facts.\n"
      "If the data does not contain the answer, say 'Not available in the"
      " current read-only views.'\n\n"
      f"DATA:\n{json.dumps(grounded_context, default=str)}\n\n"
      f"QUESTION: {question}\nANSWER:"
  )

  try:
    payload = json.dumps({
        "model": OLLAMA_MODEL,
        "prompt": prompt,
        "stream": False,
        "options": {"temperature": 0},
    }).encode("utf-8")
    req = urllib.request.Request(
        OLLAMA_URL,
        data=payload,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=8) as resp:
      body = json.loads(resp.read().decode("utf-8"))
      return body.get("response", "").strip()
  except Exception:
    # Deterministic grounded fallback if Ollama isn't running locally
    lines = ["[Read-Only View Summary — Ollama offline fallback]"]
    for item in snapshot:
      lines.append(f"- {item['metric_name']}: {item['metric_value']}")
    return "\n".join(lines)


if __name__ == "__main__":
  generate_charts_and_findings()
  print("\n=== Q&A TEST ===")
  print(
      ask_system_readonly(
          "What is the total textbook shortfall and how do the two forecast"
          " methods compare?"
      )
  )


import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

import os
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import oracledb

DB_USER = "education"
DB_PASS = "AUCA2025"
DB_DSN = "localhost:1521/XEPDB1"
OUT_DIR = r"c:\Users\User\OneDrive\Desktop\project"


def query_rows(sql):
  with oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN) as conn:
    with conn.cursor() as cur:
      cur.execute(sql)
      cols = [d[0].lower() for d in cur.description]
      return [dict(zip(cols, r)) for r in cur.fetchall()]


reg_rows = query_rows("""
    SELECT region_name, SUM(total_enrolled) AS enrolled
    FROM vw_enrollment_trends
    GROUP BY region_name
    ORDER BY enrolled DESC
    FETCH FIRST 8 ROWS ONLY
""")
print("Region rows:", len(reg_rows))

if reg_rows:
  out_path = os.path.join(OUT_DIR, "enrollment_by_region.png")
  plt.figure(figsize=(9, 4.5))
  plt.bar(
      [str(r["region_name"]) for r in reg_rows],
      [float(r["enrolled"] or 0) for r in reg_rows],
  )
  plt.xticks(rotation=30, ha="right")
  plt.title("Top Regions by Enrollment")
  plt.ylabel("Enrolled Students")
  plt.tight_layout()
  plt.savefig(out_path, dpi=150)
  plt.close()
  print("Saved:", out_path, os.path.exists(out_path))