import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "app"))
import db

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "data", "clean")

run_id = db.value("SELECT MAX(load_run_id) FROM load_runs "
                  "WHERE status = 'DONE' AND file_name NOT LIKE 'TEST%'")
if run_id is None:
    sys.exit("No finished load of the real file yet: run sql/install_all.sql first (it loads the file).")

clean = db.query(
    "SELECT src_row_no, minute_no, temperature_c, humidity_pct, mq2, mq3, mq4, mq5, "
    "       mq135, mq136, mq137, mq138, class_id, tvc_lab, quality_flag "
    "FROM sensor_readings WHERE load_run_id = :r ORDER BY src_row_no", {"r": int(run_id)})

rejects = db.query(
    "SELECT src_row_no, reason_code, reason_detail, raw_minute, raw_temp, raw_humidity, "
    "       raw_mq2, raw_mq3, raw_mq4, raw_mq5, raw_mq135, raw_mq136, raw_mq137, raw_mq138, "
    "       raw_class, raw_tvc "
    "FROM load_rejects WHERE load_run_id = :r ORDER BY TO_NUMBER(src_row_no)", {"r": int(run_id)})

os.makedirs(OUT, exist_ok=True)
clean.to_csv(os.path.join(OUT, "beef_quality_clean.csv"), index=False)
rejects.to_csv(os.path.join(OUT, "beef_quality_rejects.csv"), index=False)
print(f"Load run {run_id}: {len(clean):,} clean rows and {len(rejects):,} rejected rows written to data/clean")
