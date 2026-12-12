import os
import oracledb

from pathlib import Path
from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parents[1]

load_dotenv(BASE_DIR / ".env")


def get_connection():

    return oracledb.connect(
        user=os.getenv("DB_USER"),
        password=os.getenv("DB_PASSWORD"),
        dsn=os.getenv("DB_DSN")
    )


if __name__ == "__main__":

    with get_connection() as connection:

        with connection.cursor() as cursor:

            cursor.execute("""
                SELECT USER FROM dual
            """)

            print("Database connection successful")
            print("Connected as:", cursor.fetchone()[0])

            cursor.execute("""
                SELECT *
                FROM KIVUGUARD.VW_DATASET_SUMMARY
            """)

            for row in cursor:
                print(row)