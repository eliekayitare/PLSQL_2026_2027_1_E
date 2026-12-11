import os
import oracledb
import pandas as pd

from pathlib import Path
from dotenv import load_dotenv

load_dotenv(Path(__file__).parent / ".env")


# 1. Oracle database connection

def get_connection():
    dsn = oracledb.makedsn(
        os.getenv("DB_HOST"),
        int(os.getenv("DB_PORT", "1521")),
        service_name=os.getenv("DB_SERVICE")
    )

    return oracledb.connect(
        user=os.getenv("DB_USER"),
        password=os.getenv("DB_PASSWORD"),
        dsn=dsn
    )


# 2. Retrieve database records

def fetch_data(sql, params=None):
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(sql, params or {})

            columns = [
                col[0] for col in cursor.description
            ]

            return pd.DataFrame(
                cursor.fetchall(),
                columns=columns
            )


# 3. Execute database operations

def execute_query(sql, params=None, user_id=None):

    with get_connection() as connection:
        with connection.cursor() as cursor:

            try:
                if user_id is not None:
                    cursor.callproc(
                        "pkg_user_session.set_user",
                        [int(user_id)]
                    )

                cursor.execute(sql, params or {})

                affected_rows = cursor.rowcount

                connection.commit()

                return affected_rows

            except Exception:
                connection.rollback()
                raise

            finally:
                cursor.callproc(
                    "pkg_user_session.clear_user"
                )


# 4. Execute PL/SQL procedures

def call_procedure(name, params=None, user_id=None):

    with get_connection() as connection:
        with connection.cursor() as cursor:

            try:
                if user_id is not None:
                    cursor.callproc(
                        "pkg_user_session.set_user",
                        [int(user_id)]
                    )

                result = cursor.callproc(
                    name,
                    params or []
                )

                connection.commit()

                return result

            except Exception:
                connection.rollback()
                raise

            finally:
                cursor.callproc(
                    "pkg_user_session.clear_user"
                )


# 5. Test Oracle connection

def test_connection():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                "SELECT COUNT(*) FROM user_tables"
            )

            return cursor.fetchone()[0]


if __name__ == "__main__":
    total = test_connection()

    print("Oracle connection successful")
    print("Total database tables:", total)