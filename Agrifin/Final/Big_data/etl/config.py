import os
from pathlib import Path

import oracledb
from dotenv import load_dotenv

ENV_FILE = Path(__file__).resolve().parents[1] / ".env"
load_dotenv(dotenv_path=ENV_FILE, override=False)


def _required_setting(name: str) -> str:
    value = os.getenv(name)
    if not value:
        raise RuntimeError(
            f"Missing required setting {name}. Set it in {ENV_FILE} "
            "or in the process environment."
        )
    return value


def get_connection() -> oracledb.Connection:
    return oracledb.connect(
        user=_required_setting("ORACLE_USER"),
        password=_required_setting("ORACLE_PASSWORD"),
        dsn=_required_setting("ORACLE_DSN"),
    )


def main() -> None:
    connection = get_connection()
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT SYS_CONTEXT('USERENV', 'SESSION_USER') FROM DUAL")
            row = cursor.fetchone()
            if row is None:
                raise RuntimeError("Oracle returned no session user.")
            print("Connected to Oracle.")
            print(f"Active Session User: {row[0]}")
            driver_mode = "Thin" if oracledb.is_thin_mode() else "Thick"
            print(f"Oracle Driver Mode: {driver_mode}")
    finally:
        connection.close()


if __name__ == "__main__":
    main()
