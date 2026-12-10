
import csv
import time
from db_config import connect
import oracledb

CSV_FILE   = r"C:\air_quality_project\data\Kigali-Data-Processed.csv"
ONLY_DAYS  = None                           
BATCH_SIZE = 10_000                           
# ------------------------------------------------------------------------------------

INSERT_SQL = """
    INSERT INTO stg_air_raw (file_row, device, datetime_utc, lat, lon, pm25, speed, tile_id)
    VALUES (:1, :2, :3, :4, :5, :6, :7, :8)
"""


def as_text(value):
   
    if value is None:
        return None
    value = value.strip()
    return value if value != "" else None


def main():
    started = time.time()

    connection = connect()               
    cursor = connection.cursor()
    cursor.execute("TRUNCATE TABLE stg_air_raw")
    cursor.setinputsizes(oracledb.DB_TYPE_NUMBER, 60, 40, 40, 40, 40, 40, 40)

    rows_in_file = 0   
    rows_sent = 0         
    batch = []            

    with open(CSV_FILE, "r", encoding="utf-8-sig", newline="") as csv_file:
    reader = csv.DictReader(csv_file)      
    for row in reader:
        rows_in_file += 1

    if ONLY_DAYS is not None and row["Date_ft"] not in ONLY_DAYS:
            continue

    batch.append((
    rows_in_file,                      
         as_text(row["device"]),
         as_text(row["datetime"]),
        as_text(row["lat"]),
        as_text(row["lon"]),
        as_text(row["pm25"]),
        as_text(row["Speed"]),
        as_text(row["tile_id"]),
            ))

    if len(batch) == BATCH_SIZE:           
     cursor.executemany(INSERT_SQL, batch)
    rows_sent += len(batch)
         batch = []
         if rows_sent % 50_000 == 0:
          print(f"   ... {rows_sent:,} rows sent")

    if batch:                                    
        cursor.executemany(INSERT_SQL, batch)
        rows_sent += len(batch)

   
    connection.commit()
    cursor.execute("SELECT COUNT(*) FROM stg_air_raw")
    rows_in_oracle = cursor.fetchone()[0]

    cursor.close()
    connection.close()

    print()
    print(f"Rows read from the CSV file ........ {rows_in_file:,}")
    print(f"Rows sent to staging ............... {rows_sent:,}")
    print(f"Rows counted inside Oracle ......... {rows_in_oracle:,}")
    print(f"Time ............................... {time.time() - started:.1f} seconds")
    print("CHECK: OK, Oracle holds every row we sent." if rows_sent == rows_in_oracle
          else "WARNING: the counts differ, tell me.")


if __name__ == "__main__":
    main()
