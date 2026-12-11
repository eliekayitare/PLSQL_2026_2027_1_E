import oracledb

DB_USER = "education"
DB_PASS = "AUCA2025"
DB_DSN = "localhost:1521/XEPDB1"


def ask_topic(topic: str) -> str:
  with oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN) as conn:
    with conn.cursor() as cur:
      return cur.callfunc("fn_qa_answer", str, [topic])


def print_snapshot():
  with oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN) as conn:
    with conn.cursor() as cur:
      cur.execute(
          "SELECT metric_name, metric_value FROM vw_qa_executive_snapshot"
      )
      for name, val in cur.fetchall():
        print(f"- {name}: {val}")


if __name__ == "__main__":
  print("=== Read-Only Executive Snapshot ===")
  print_snapshot()
  print("\n=== Quick Q&A Prompts ===")
  for t in ["ENROLLMENT", "TEXTBOOKS", "ALERTS", "FORECAST"]:
    print(f"[{t}] -> {ask_topic(t)}")