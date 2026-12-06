import csv
import getpass
import oracledb

FOLDER = r"C:\F1Data"
DSN = "localhost:1521/XEPDB1"
FILES = [
    ("circuits", "stg_circuits", 9),
    ("constructors", "stg_constructors", 5),
    ("drivers", "stg_drivers", 9),
    ("seasons", "stg_seasons", 2),
    ("status", "stg_status", 2),
    ("races", "stg_races", 8),
    ("results", "stg_results", 18),
    ("pit_stops", "stg_pit_stops", 7),
]
EXPECTED = {
    "circuits": 78, "constructors": 205, "drivers": 835, "seasons": 77,
    "status": 136, "races": 1169, "results": 26313, "pit_stops": 13029,
}

password = getpass.getpass("fia_project password: ")
conn = oracledb.connect(user="fia_project", password=password, dsn=DSN)
cur = conn.cursor()

for name, table, ncols in FILES:
    with open(f"{FOLDER}\\{name}.csv", newline="", encoding="utf-8-sig") as f:
        reader = csv.reader(f)
        next(reader)
        rows = [r[:ncols] for r in reader if r]
    binds = ",".join(f":{i}" for i in range(1, ncols + 1))
    cur.execute(f"TRUNCATE TABLE {table}")
    cur.executemany(f"INSERT INTO {table} VALUES ({binds})", rows)
    conn.commit()
    cur.execute(f"SELECT COUNT(*) FROM {table}")
    loaded = cur.fetchone()[0]
    verdict = "OK" if loaded == EXPECTED[name] else "MISMATCH"
    print(f"{name:14} read={len(rows):6} loaded={loaded:6} expected={EXPECTED[name]:6} {verdict}")

conn.close()
