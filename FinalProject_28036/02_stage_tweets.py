import csv
import json
from getpass import getpass
from pathlib import Path

import oracledb


CSV_FILE = Path(__file__).with_name("tweets_ai_sample.csv")

INSERT_ROW = """
    INSERT INTO tweet_staging (
        batch_id, source_row_number, raw_tweet_id, raw_created_at,
        raw_language, raw_likes, raw_retweets, raw_replies,
        raw_tweet_text, raw_hashtags, raw_record
    ) VALUES (
        :batch_id, :row_number, :tweet_id, :created_at,
        :language, :likes, :retweets, :replies,
        :tweet_text, :hashtags, :raw_record
    )
"""


def read_csv():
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

    return rows


def main():
    rows = read_csv()
    print(f"CSV records read: {len(rows):,}")

    # Use the host and port from your SQL Developer connection.
    dsn = "localhost:1521/XEPDB1"
    password = getpass("Oracle password for SOCIAL_28036: ")

    with oracledb.connect(user="social_28036", password=password, dsn=dsn) as conn:
        with conn.cursor() as cursor:
            batch_id_out = cursor.var(oracledb.DB_TYPE_NUMBER)

            cursor.execute(
                """
                INSERT INTO import_batches (source_file)
                VALUES (:file_name)
                RETURNING batch_id INTO :batch_id_out
                """,
                file_name=CSV_FILE.name,
                batch_id_out=batch_id_out,
            )

            batch_id = batch_id_out.getvalue()[0]
            for row in rows:
                row["batch_id"] = batch_id

            cursor.setinputsizes(
                tweet_text=oracledb.DB_TYPE_CLOB,
                hashtags=oracledb.DB_TYPE_CLOB,
                raw_record=oracledb.DB_TYPE_CLOB,
            )
            cursor.executemany(INSERT_ROW, rows)

        conn.commit()

    print(f"Batch {batch_id}: {len(rows):,} records staged.")


if __name__ == "__main__":
    main()

