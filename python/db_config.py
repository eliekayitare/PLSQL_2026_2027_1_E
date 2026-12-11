
import os
import oracledb


def _read_env_file():
    here = os.path.dirname(os.path.abspath(__file__))
    path = os.path.join(here, "..", ".env")
    values = {}

    if os.path.exists(path):
        with open(path, "r", encoding="utf-8-sig") as f:
            for line in f:
                line = line.strip()

                if line and not line.startswith("#") and "=" in line:
                    key, value = line.split("=", 1)
                    values[key.strip()] = value.strip().strip('"').strip("'")

    return values


def connect(prefix="DB"):
    """Open a connection. DB = project user; AI = read-only AI user."""

    env = _read_env_file()

    user = os.environ.get(f"{prefix}_USER") or env.get(f"{prefix}_USER")
    password = os.environ.get(f"{prefix}_PASSWORD") or env.get(f"{prefix}_PASSWORD")

    dsn = (
        os.environ.get(f"{prefix}_DSN")
        or env.get(f"{prefix}_DSN")
        or env.get("DB_DSN")
        or "localhost:1521/XEPDB1"
    )

    if not user or not password:
        raise SystemExit(
            f"Missing {prefix}_USER or {prefix}_PASSWORD. "
            "Create the .env file in the project folder (see .env.example)."
        )

    return oracledb.connect(
        user=user,
        password=password,
        dsn=dsn
    )
