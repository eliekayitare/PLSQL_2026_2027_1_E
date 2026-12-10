# Name: ISIMBI KABERA Ghislaine
# Student ID: 28036
# Purpose: Read the tweets CSV and send its raw rows to Oracle staging.

import argparse
import csv
import json
from getpass import getpass
from pathlib import Path

import oracledb


# The CSV should be in the same folder as this script.
CSV_FILE = Path(__file__).with_name("tweets_ai_sample.csv")
DSN = "localhost:1521/XEPDB1"

# The names beginning with ":" match the keys in each row dictionary.
# Oracle checks the user's role and batch status inside STAGE_ROW.
STAGE_ROW = """
BEGIN
    SOCIAL_28036.admin_pkg.stage_row(
        :batch_id, :row_number, :tweet_id, :created_at,
        :language, :likes, :retweets, :replies,
        :tweet_text, :hashtags, :raw_record
    );
END;
"""


def read_csv(test_mode):
    """Read the raw CSV values and keep a copy of each complete row."""
    rows = []

    with CSV_FILE.open(encoding="utf-8-sig", newline="") as csv_file:
        reader = csv.DictReader(csv_file, strict=True)

        for row_number, row in enumerate(reader, start=1):
            rows.append({
                "row_number": row_number,
                "tweet_id": row["id"],
                "created_at": row["created_at"],
                "language": row["language"],
                "likes": row["likes_count"],
                "retweets": row["retweets_count"],
                "replies": row["replies_count"],
                "tweet_text": row["tweet"],
                "hashtags": row["hashtags"],
                "raw_record": json.dumps(row, ensure_ascii=False),
            })

            if test_mode:
                break  # In test mode, read only the first data row.

    return rows


def stage_sample(cursor, test_mode=False):
    """Stage the bundled dataset. The caller commits or rolls back."""
    rows = read_csv(test_mode)
    if not rows:
        raise ValueError("The sample CSV has no data rows.")
    batch_id_out = cursor.var(oracledb.DB_TYPE_NUMBER)
    cursor.callproc("SOCIAL_28036.admin_pkg.start_import", [CSV_FILE.name, batch_id_out])
    batch_id = batch_id_out.getvalue()
    for row in rows:
        row["batch_id"] = batch_id
    cursor.setinputsizes(
        tweet_text=oracledb.DB_TYPE_CLOB,
        hashtags=oracledb.DB_TYPE_CLOB,
        raw_record=oracledb.DB_TYPE_CLOB,
    )
    cursor.executemany(STAGE_ROW, rows)
    return batch_id, len(rows)


def main():
    parser = argparse.ArgumentParser(description="Stage the tweets CSV in Oracle.")
    parser.add_argument("--test", action="store_true",
                        help="Stage one row and roll back.")
    args = parser.parse_args()
    password = getpass("Oracle password for SOCIAL_28036: ")

    with oracledb.connect(user="social_28036", password=password, dsn=DSN) as conn:
        with conn.cursor() as cursor:
            batch_id, count = stage_sample(cursor, args.test)
        if args.test:
            conn.rollback()
            print(f"Test passed: {count} row staged through ADMIN_PKG and rolled back.")
        else:
            conn.commit()
            print(f"Batch {batch_id}: {count:,} records staged.")


if __name__ == "__main__":
    main()
