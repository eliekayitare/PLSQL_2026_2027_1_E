"""Securely smoke-test the isolated SLLPAS web app, then run it on localhost."""
from getpass import getpass
import importlib.util
import os
from pathlib import Path
import re
import secrets
import socket
import sys

import requests


ROOT = Path(__file__).resolve().parent
DSN = "127.0.0.1:1522/SLLPAS_TEST"
PROXY_USER = "SLLPAS_FLASK"
ROLES = (
    ("SLLPAS_ADMIN", "admin", "ADMIN"),
    ("SLLPAS_MANAGER_ONE", "manager_one", "MANAGER"),
    ("SLLPAS_OFFICER_ONE", "officer_one", "OFFICER"),
    ("SLLPAS_PASSENGER_ONE", "passenger_one", "PASSENGER"),
)
ROUTES = ("/", "/analytics", "/predictions", "/claims", "/assistant")
CHARTS = (
    "q1_top_airports.png", "q2_outcomes.png", "q2_top_items.png",
    "q3_month_of_year.png", "q3_weekday.png", "q3_yearly_trend.png",
    "q4_paid_by_airline.png", "q4_paid_by_item.png",
)


def tcp_open(port):
    with socket.socket() as client:
        client.settimeout(2)
        return client.connect_ex(("127.0.0.1", port)) == 0


def safe_error(error, secrets_to_hide):
    detail = str(error)
    for value in secrets_to_hide:
        if value:
            detail = detail.replace(value, "[redacted]")
    code = None
    if getattr(error, "args", None):
        first = error.args[0]
        code = getattr(first, "full_code", None) or getattr(first, "code", None)
    return f"{code}: {detail}" if code else detail


def identity_check(web, connection, account, expected_role, require_proxy):
    identity = web._identity(connection, require_proxy=require_proxy)
    with connection.cursor() as cursor:
        session_user, proxy_user, pdb, service = cursor.execute(
            "SELECT SYS_CONTEXT('USERENV','SESSION_USER'), "
            "SYS_CONTEXT('USERENV','PROXY_USER'), "
            "SYS_CONTEXT('USERENV','CON_NAME'), "
            "SYS_CONTEXT('USERENV','SERVICE_NAME') FROM dual"
        ).fetchone()
    expected_proxy = PROXY_USER if require_proxy else None
    if (identity["role"] != expected_role
            or identity["username"].lower() != account.removeprefix("SLLPAS_").lower()
            or session_user != account
            or proxy_user != expected_proxy
            or pdb != "SLLPAS_TEST"
            or "SLLPAS_TEST" not in service.upper()):
        raise RuntimeError(
            f"Identity mismatch for {account}: role={identity['role']} "
            f"session={session_user} proxy={proxy_user} pdb={pdb} service={service}"
        )


def csrf_from(response):
    match = re.search(rb'name="csrf_token" value="([^"]+)"', response.data)
    if not match:
        raise RuntimeError("CSRF token was not rendered in the page.")
    return match.group(1).decode("ascii")


def main():
    for module in ("flask", "oracledb", "requests"):
        if importlib.util.find_spec(module) is None:
            raise RuntimeError(f"Required Python dependency is missing: {module}")
    if not tcp_open(1522):
        raise RuntimeError("Test Oracle listener is not reachable at 127.0.0.1:1522.")
    if not tcp_open(11434):
        raise RuntimeError("Ollama is not listening at 127.0.0.1:11434.")

    tags = requests.get("http://127.0.0.1:11434/api/tags", timeout=5)
    tags.raise_for_status()
    model_names = [model.get("name", "") for model in tags.json().get("models", [])]
    if not any(name == "qwen2.5:0.5b" or name.startswith("qwen2.5:0.5b-") for name in model_names):
        raise RuntimeError("Ollama is responding, but required model qwen2.5:0.5b is not installed.")
    print("PASS | Ollama API and qwen2.5:0.5b model")

    proxy_password = getpass("SLLPAS_FLASK proxy password (hidden): ")
    passwords = {account: getpass(f"{account} password (hidden): ") for account, _, _ in ROLES}
    if not proxy_password or any(not value for value in passwords.values()):
        raise RuntimeError("Proxy password and all four role passwords are required.")

    os.environ["ORACLE_DSN"] = DSN
    os.environ["ORACLE_PROXY_USER"] = PROXY_USER
    os.environ["ORACLE_PROXY_PASSWORD"] = proxy_password
    os.environ["FLASK_SECRET_KEY"] = secrets.token_urlsafe(48)
    os.environ["FLASK_COOKIE_SECURE"] = "0"  # Local HTTP demo only.

    spec = importlib.util.spec_from_file_location("sllpas_test_web", ROOT / "12_web_app.py")
    web = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(web)
    web.app.config.update(TESTING=True, SESSION_COOKIE_SECURE=False)
    failures = []
    clients = {}
    try:
        for account, username, expected_role in ROLES:
            try:
                import oracledb
                direct = oracledb.connect(user=account, password=passwords[account], dsn=DSN)
                try:
                    identity_check(web, direct, account, expected_role, require_proxy=False)
                finally:
                    direct.close()

                proxy = oracledb.connect(
                    user=f"{PROXY_USER}[{account}]", password=proxy_password, dsn=DSN
                )
                try:
                    identity_check(web, proxy, account, expected_role, require_proxy=True)
                finally:
                    proxy.close()
                print(f"PASS | Direct and proxy Oracle login | {expected_role}")

                client = web.app.test_client()
                login_page = client.get("/login")
                rejected_csrf = client.post("/login", data={
                    "csrf_token": "invalid-token",
                    "username": username,
                    "password": passwords[account],
                })
                if rejected_csrf.status_code != 400:
                    raise RuntimeError(
                        f"Invalid CSRF token returned HTTP {rejected_csrf.status_code}; expected 400."
                    )
                print(f"PASS | CSRF rejects invalid token | {expected_role}")
                login_response = client.post("/login", data={
                    "csrf_token": csrf_from(login_page),
                    "username": username,
                    "password": passwords[account],
                })
                if login_response.status_code != 302 or login_response.headers.get("Location", "").endswith("/login"):
                    raise RuntimeError(f"Flask login failed with HTTP {login_response.status_code}.")
                clients[expected_role] = client

                expected = {path: (403 if expected_role == "PASSENGER" and path in
                                   ("/analytics", "/predictions") else 200) for path in ROUTES}
                for path, status in expected.items():
                    response = client.get(path)
                    if response.status_code != status:
                        raise RuntimeError(f"{path} returned HTTP {response.status_code}; expected {status}.")
                    if path == "/predictions" and status == 200:
                        forecast_count = re.search(
                            rb"Forecast rows</p>\s*<strong>([0-9,]+)</strong>", response.data
                        )
                        if not forecast_count or int(forecast_count.group(1).replace(b",", b"")) < 1:
                            raise RuntimeError("Predictions page loaded without stored forecast rows.")
                print(f"PASS | Authenticated route access | {expected_role}")
                if expected_role in {"ADMIN", "MANAGER", "OFFICER", "PASSENGER"}:
                    assistant_page = client.get("/assistant")
                    ai_response = client.post("/assistant", data={
                        "csrf_token": csrf_from(assistant_page),
                        "question": "How many claims were recorded in 2015?",
                    })
                    if (ai_response.status_code != 200
                            or b"Verified answer" not in ai_response.data
                            or b"Sorry, the AI service is unavailable." in ai_response.data):
                        raise RuntimeError(
                            f"Oracle-grounded AI request returned HTTP {ai_response.status_code}."
                        )
                    print(f"PASS | Oracle-grounded AI and Ollama response | {expected_role}")

            except Exception as error:
                failures.append(f"{expected_role}: {safe_error(error, [proxy_password, *passwords.values()])}")
                print(f"FAIL | Oracle/login/routes | {expected_role} | {safe_error(error, [proxy_password, *passwords.values()])}")

        if len(clients) == 4:
            admin = clients["ADMIN"]
            charts_ok = True
            for chart in CHARTS:
                response = admin.get("/static/charts/" + chart)
                if response.status_code != 200:
                    charts_ok = False
                    failures.append(f"Analytics chart {chart}: HTTP {response.status_code}")
            if charts_ok:
                print("PASS | Analytics chart assets")

        for client in clients.values():
            try:
                page = client.get("/assistant")
                client.post("/logout", data={"csrf_token": csrf_from(page)})
            except Exception:
                pass
    finally:
        passwords.clear()

    if failures:
        for failure in failures:
            print(f"FAIL | {failure}")
        raise RuntimeError("Runtime smoke checks failed; Flask server was not started.")
    if tcp_open(5000):
        raise RuntimeError("Port 5000 is already in use; Flask was not started.")

    web.app.config.update(TESTING=False)
    print("PASS | Runtime checks complete; starting Flask at http://127.0.0.1:5000")
    web.app.run(host="127.0.0.1", port=5000, debug=False, use_reloader=False)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("Stopped.")
    except Exception as error:
        print(f"FAIL | {safe_error(error, [])}")
        sys.exit(1)
