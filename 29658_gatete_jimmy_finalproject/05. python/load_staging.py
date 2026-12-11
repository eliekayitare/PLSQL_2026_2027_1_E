import oracledb

conn = oracledb.connect(
    user="education", password="AUCA2025", dsn="localhost:1521/XEPDB1"
)
cur = conn.cursor()

cur.execute("SELECT COUNT(*) FROM stg_education_raw")
print("Staged rows:", cur.fetchone()[0])

cur.execute("""
    SELECT stg_id, ref_area, comp_breakdown_1, sex, time_period, obs_value
    FROM stg_education_raw
    WHERE ROWNUM <= 5
""")
for row in cur.fetchall():
  print(row)

cur.close()
conn.close()

from pathlib import Path
import oracledb
import pandas as pd

BASE_DIR = Path(__file__).resolve().parent

for candidate in ["WB_EDSTATS_SE_ENRL.csv", "WB_EDSTATS_SE_ENRL.csv.csv"]:
  csv_path = BASE_DIR / candidate
  if csv_path.exists():
    break
else:
  raise FileNotFoundError(
      f"Could not find WB_EDSTATS_SE_ENRL.csv in {BASE_DIR}"
  )

df = pd.read_csv(csv_path, dtype=str)


def clean_str(val, max_len=180):
  if val is None or pd.isna(val):
    return None
  s = str(val).strip()
  if not s:
    return None
  return s[:max_len]


conn = oracledb.connect(
    user="education", password="AUCA2025", dsn="localhost:1521/XEPDB1"
)
cur = conn.cursor()

cur.execute("TRUNCATE TABLE stg_education_raw")

rows = [
    (
        clean_str(r.get("REF_AREA"), 50),
        clean_str(r.get("REF_AREA_LABEL"), 180),
        clean_str(r.get("INDICATOR"), 100),
        clean_str(r.get("INDICATOR_LABEL"), 250),
        clean_str(r.get("SEX"), 20),
        clean_str(r.get("SEX_LABEL"), 100),
        clean_str(r.get("COMP_BREAKDOWN_1"), 100),
        clean_str(r.get("COMP_BREAKDOWN_1_LBL"), 180),
        clean_str(r.get("TIME_PERIOD"), 20),
        clean_str(r.get("OBS_VALUE"), 100),
        clean_str(r.get("OBS_STATUS"), 20),
        clean_str(r.get("UNIT_MEASURE"), 50),
    )
    for _, r in df.iterrows()
]

sql = """
INSERT INTO stg_education_raw (
    ref_area, ref_area_label, indicator, indicator_label,
    sex, sex_label, comp_breakdown_1, comp_breakdown_1_lbl,
    time_period, obs_value, obs_status, unit_measure
) VALUES (:1, :2, :3, :4, :5, :6, :7, :8, :9, :10, :11, :12)
"""

try:
  batch_size = 1000
  for i in range(0, len(rows), batch_size):
    cur.executemany(sql, rows[i : i + batch_size])
  conn.commit()
  cur.execute("SELECT COUNT(*) FROM stg_education_raw")
  print("Staged rows after load:", cur.fetchone()[0])
except oracledb.Error as err:
  (e,) = err.args
  print("Oracle Error Code:", e.code)
  print("Oracle Error Message:", e.message)
  conn.rollback()
finally:
  cur.close()
  conn.close()