"""Interactive Phase 5 live verification.

Run this script manually from a separate VS Code terminal. It prompts for
application passwords with getpass and never prints or writes credentials or
session tokens. It does not change permanent project data. The only database
cleanup is revocation of sessions created by this run.

The API must already be running, for example:
    .venv\\Scripts\\python.exe backend\\app.py
"""

from __future__ import annotations

import argparse
import os
import sys
import time
from dataclasses import dataclass
from getpass import getpass
from pathlib import Path
from typing import Any

import requests

try:
    import oracledb
except ImportError:  # pragma: no cover - reported as a live-environment skip
    oracledb = None

try:
    from dotenv import load_dotenv
except ImportError:  # pragma: no cover - requirements include python-dotenv
    load_dotenv = None


ROOT = Path(__file__).resolve().parents[1]
if load_dotenv:
    load_dotenv(ROOT / "backend" / ".env")

BASELINE = {
    "respondents": 20831,
    "comparable_sample": 20164,
    "past_month_drinkers": 5565,
    "districts": 30,
    "provinces": 5,
    "history_rows": 25,
    "history_first": 2000,
    "history_last": 2024,
}

ENDPOINTS = [
    "/api/statistics/districts",
    "/api/statistics/age",
    "/api/statistics/gender",
    "/api/statistics/residence",
    "/api/statistics/weighted",
    "/api/statistics/history",
    "/api/predictions",
]


@dataclass
class Actor:
    name: str
    username: str
    password: str
    session: requests.Session
    user: dict[str, Any]


class Checks:
    def __init__(self) -> None:
        self.passed = 0
        self.failed = 0
        self.skipped = 0

    def ok(self, condition: bool, message: str) -> None:
        if condition:
            self.passed += 1
            print(f"PASS: {message}")
        else:
            self.failed += 1
            print(f"FAIL: {message}")

    def skip(self, message: str) -> None:
        self.skipped += 1
        print(f"SKIP: {message}")

    def summary(self) -> int:
        print(f"\nSummary: {self.passed} passed, {self.failed} failed, {self.skipped} skipped")
        return 1 if self.failed else 0


def close_enough(actual: float, expected: float, tolerance: float = 0.02) -> bool:
    return abs(actual - expected) <= tolerance


def request_json(session: requests.Session, base_url: str, path: str, **kwargs: Any) -> tuple[requests.Response, Any, float]:
    started = time.perf_counter()
    response = session.get(f"{base_url.rstrip('/')}{path}", timeout=30, **kwargs)
    elapsed_ms = (time.perf_counter() - started) * 1000
    try:
        body = response.json()
    except ValueError:
        body = None
    return response, body, elapsed_ms


def login(base_url: str, username: str, password: str, checks: Checks) -> Actor | None:
    session = requests.Session()
    try:
        response = session.post(
            f"{base_url.rstrip('/')}/api/auth/login",
            json={"username": username, "password": password},
            timeout=45,
        )
    except requests.RequestException as error:
        checks.ok(False, f"login request for {username} reached the API ({type(error).__name__})")
        return None
    checks.ok(response.status_code == 200, f"login accepted for {username}")
    if response.status_code != 200:
        return None
    user = response.json().get("user", {})
    checks.ok("password" not in response.text.lower(), f"login response for {username} contains no password field")
    checks.ok("hehe_session" in session.cookies and "hehe_csrf" in session.cookies, f"secure session and CSRF cookies issued for {username}")
    return Actor(user.get("role", username), username, password, session, user)


def verify_endpoint_access(base_url: str, actors: list[Actor], checks: Checks) -> None:
    for actor in actors:
        print(f"\n{actor.name} endpoint access")
        for path in ENDPOINTS:
            response, body, elapsed = request_json(actor.session, base_url, path)
            allowed = actor.name in {"ADMIN", "ANALYST"} or path in {"/api/statistics/districts", "/api/statistics/history"}
            expected = 200 if allowed else 403
            checks.ok(response.status_code == expected, f"{actor.name} {path} returned {response.status_code}, expected {expected}")
            if response.status_code == 200 and body is not None:
                checks.ok("respondent_id" not in response.text and "password" not in response.text.lower(), f"{actor.name} {path} exposes no private respondent or password fields")
            print(f"  {path}: {elapsed:.1f} ms")

    admin = next(actor for actor in actors if actor.name == "ADMIN")
    analyst = next(actor for actor in actors if actor.name == "ANALYST")
    officer = next(actor for actor in actors if actor.name == "OFFICER")
    checks.ok(admin.session.get(f"{base_url.rstrip('/')}/api/admin/access", timeout=30).status_code == 200, "administrator session remains isolated and authorized")
    checks.ok(analyst.session.get(f"{base_url.rstrip('/')}/api/admin/access", timeout=30).status_code == 403, "analyst session cannot inherit administrator context")
    checks.ok(officer.session.get(f"{base_url.rstrip('/')}/api/admin/access", timeout=30).status_code == 403, "officer session cannot inherit administrator context")
    checks.ok(admin.session.get(f"{base_url.rstrip('/')}/api/admin/access", timeout=30).status_code == 200, "administrator context remains correct after other sessions")


def verify_unauthorized(base_url: str, checks: Checks) -> None:
    anonymous = requests.Session()
    for path in ENDPOINTS:
        response, _, _ = request_json(anonymous, base_url, path)
        checks.ok(response.status_code == 401, f"anonymous request to {path} rejected")


def verify_dashboard_and_filters(base_url: str, admin: Actor, officer: Actor, checks: Checks) -> None:
    response, body, _ = request_json(admin.session, base_url, "/api/dashboard")
    checks.ok(response.status_code == 200, "administrator dashboard remains authorized")
    if response.status_code == 200:
        metrics = body["metrics"]
        for key in ("respondents", "comparable_sample", "past_month_drinkers", "districts", "provinces"):
            checks.ok(metrics.get(key) == BASELINE[key], f"dashboard {key} matches baseline")

    response, _, _ = request_json(admin.session, base_url, "/api/statistics/districts?search=" + "x" * 51)
    checks.ok(response.status_code == 400, "overlong district search is rejected")
    response, _, _ = request_json(admin.session, base_url, "/api/statistics/history?from=2024&to=2000")
    checks.ok(response.status_code == 400, "reversed historical range is rejected")

    response, body, _ = request_json(officer.session, base_url, "/api/statistics/districts?search=Gisagara")
    checks.ok(response.status_code == 200, "officer district statistics request succeeds")
    if response.status_code == 200:
        rows = body.get("rows", [])
        checks.ok(all(row.get("district_id") == officer.user.get("district_id") for row in rows), "officer cannot bypass assigned-district scope with a filter")
    response, _, _ = request_json(officer.session, base_url, "/api/district/999999/access")
    checks.ok(response.status_code == 403, "officer is denied an unauthorized district")


def verify_results(base_url: str, analyst: Actor, checks: Checks) -> None:
    response, body, _ = request_json(analyst.session, base_url, "/api/statistics/districts")
    checks.ok(response.status_code == 200, "district statistics available to analyst")
    if response.status_code == 200:
        rows = body["rows"]
        checks.ok(len(rows) == BASELINE["districts"], "district count matches baseline")
        checks.ok(len({row["province_name"] for row in rows}) == BASELINE["provinces"], "province count matches baseline")
        gisagara = next((row for row in rows if row["district_name"].lower() == "gisagara"), None)
        checks.ok(gisagara is not None and close_enough(gisagara["sample_percent"], 48.59), "Gisagara sample percentage matches baseline")

    response, body, _ = request_json(analyst.session, base_url, "/api/statistics/history")
    checks.ok(response.status_code == 200, "historical statistics available to analyst")
    if response.status_code == 200:
        rows = body["rows"]
        checks.ok(len(rows) == BASELINE["history_rows"], "historical row count matches baseline")
        checks.ok(rows[0]["year"] == BASELINE["history_first"] and rows[-1]["year"] == BASELINE["history_last"], "historical period is 2000-2024")

    response, body, _ = request_json(analyst.session, base_url, "/api/statistics/weighted")
    checks.ok(response.status_code == 200, "weighted statistics available to analyst")
    if response.status_code == 200:
        national = {row["gender"]: row["weighted_percent"] for row in body if row["group_type"] == "NATIONAL"}
        checks.ok(close_enough(national.get("F", -999), 18.00), "female weighted national estimate matches baseline")
        checks.ok(close_enough(national.get("M", -999), 50.22), "male weighted national estimate matches baseline")

    response, body, _ = request_json(analyst.session, base_url, "/api/predictions")
    checks.ok(response.status_code == 200, "predictions available to analyst")
    if response.status_code == 200:
        models = {row["model"]: row for row in body["models"]}
        checks.ok(close_enough(models["LINEAR_REGRESSION"]["predicted_value"], 4.4886272, 0.0001), "linear regression estimate matches baseline")
        checks.ok(close_enough(models["MOVING_AVERAGE"]["predicted_value"], 4.13450399, 0.0001), "moving average estimate matches baseline")
        checks.ok(models["LINEAR_REGRESSION"]["selected"] is True, "linear regression remains selected")


def verify_csrf_and_rate_limit(base_url: str, admin: Actor, checks: Checks) -> None:
    csrf_session = requests.Session()
    csrf_session.cookies.set("hehe_session", admin.session.cookies.get("hehe_session"))
    response = csrf_session.post(f"{base_url.rstrip('/')}/api/auth/logout", timeout=30)
    checks.ok(response.status_code == 403, "logout without CSRF token is rejected")
    response = admin.session.post(f"{base_url.rstrip('/')}/api/auth/logout", headers={"X-CSRF-Token": "incorrect"}, timeout=30)
    checks.ok(response.status_code == 403, "logout with incorrect CSRF token is rejected")

    csrf = admin.session.cookies.get("hehe_csrf")
    response = admin.session.post(f"{base_url.rstrip('/')}/api/auth/logout", headers={"X-CSRF-Token": csrf}, timeout=30)
    checks.ok(response.status_code == 200, "logout with correct CSRF token succeeds")

    probe = requests.Session()
    try:
        configured_limit = max(1, int(os.getenv("LOGIN_RATE_LIMIT", "5")))
    except ValueError:
        configured_limit = 5
    last_response = None
    for attempt in range(configured_limit + 1):
        response = probe.post(f"{base_url.rstrip('/')}/api/auth/login", json={"username": "phase5_rate_limit_probe", "password": "deliberately-wrong"}, timeout=45)
        last_response = response
        if attempt < configured_limit:
            checks.ok(response.status_code in {401, 429}, f"rate-limit probe attempt {attempt + 1} handled")
    checks.ok(last_response is not None and last_response.status_code == 429, "excessive login attempts are rate limited")


def revoke_test_sessions(base_url: str, actors: list[Actor]) -> None:
    for actor in actors:
        try:
            csrf = actor.session.cookies.get("hehe_csrf")
            session_token = actor.session.cookies.get("hehe_session")
            if session_token and csrf:
                actor.session.post(
                    f"{base_url.rstrip('/')}/api/auth/logout",
                    headers={"X-CSRF-Token": csrf},
                    timeout=30,
                )
        except requests.RequestException:
            pass


def direct_oracle_checks(checks: Checks, actors: list[Actor]) -> None:
    """Compare the approved views and integrity counts without mutating data."""
    if oracledb is None:
        checks.skip("python-oracledb is unavailable; direct Oracle checks not run")
        return
    password = os.getenv("ORACLE_PASSWORD", "")
    if not password or password.startswith("replace_with_"):
        checks.skip("ORACLE_PASSWORD is not configured; API checks still ran")
        return
    connection = None
    try:
        connection = oracledb.connect(user=os.getenv("ORACLE_USER", "HEHE_RW"), password=password, dsn=os.getenv("ORACLE_DSN", "localhost:1521/XEPDB1"))
        cursor = connection.cursor()
        for table, expected in (("USER_TABLES", 21),):
            cursor.execute(f"SELECT COUNT(*) FROM {table}")
            checks.ok(cursor.fetchone()[0] == expected, f"database has {expected} tables")
        queries = {
            "respondents": "SELECT COUNT(*) FROM respondents",
            "history": "SELECT COUNT(*) FROM alcohol_history",
            "forecasts": "SELECT COUNT(*) FROM forecasts",
            "alerts": "SELECT COUNT(*) FROM alerts",
        }
        expected = {"respondents": 20831, "history": 25, "forecasts": 2, "alerts": 12}
        for name, query in queries.items():
            cursor.execute(query)
            checks.ok(cursor.fetchone()[0] == expected[name], f"database {name} count matches baseline")
        cursor.execute("SELECT COUNT(*) FROM user_objects WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'PROCEDURE', 'TRIGGER') AND status <> 'VALID'")
        checks.ok(cursor.fetchone()[0] == 0, "existing Oracle packages, procedures and triggers are valid")
        cursor.execute("SELECT COUNT(*) FROM vw_rw_history_stats")
        checks.ok(cursor.fetchone()[0] == 25, "history API source view has 25 observations")

        # Exercise package state on one physical connection. Tokens remain in
        # memory only and are revoked before this connection is closed.
        tokens = []

        def current_user_id() -> int:
            value = cursor.var(int)
            cursor.execute("BEGIN :user_id := pkg_rw_security.current_user_id; END;", user_id=value)
            return int(value.getvalue())

        for actor in actors:
            token = cursor.var(str, size=128)
            expires = cursor.var(oracledb.DB_TYPE_TIMESTAMP_TZ)
            cursor.callproc("pkg_rw_security.login_session", [actor.username, actor.password, token, expires])
            raw_token = token.getvalue()
            tokens.append(raw_token)
            cursor.callproc("pkg_rw_security.authenticate_session", [raw_token])
            checks.ok(current_user_id() == actor.user["user_id"], f"Oracle package context is correct for {actor.name}")

        admin = next(actor for actor in actors if actor.name == "ADMIN")
        cursor.callproc("pkg_rw_security.authenticate_session", [tokens[0]])
        failed_login_cleared = False
        try:
            cursor.callproc("pkg_rw_security.login_session", [admin.username, "deliberately-wrong-password", cursor.var(str, size=128), cursor.var(oracledb.DB_TYPE_TIMESTAMP_TZ)])
        except Exception:
            try:
                current_user_id()
            except Exception:
                failed_login_cleared = True
        checks.ok(failed_login_cleared, "failed Oracle authentication clears prior package state")
        for raw_token in tokens:
            cursor.callproc("pkg_rw_security.logout_session", [raw_token])
    except Exception as error:
        checks.ok(False, f"direct Oracle verification completed ({type(error).__name__})")
    finally:
        if connection is not None:
            connection.rollback()
            connection.close()


def main() -> int:
    parser = argparse.ArgumentParser(description="Run live Phase 5 API and Oracle verification.")
    parser.add_argument("--base-url", default=os.getenv("PHASE5_API_URL", "http://127.0.0.1:5000"))
    args = parser.parse_args()
    checks = Checks()

    try:
        health = requests.get(f"{args.base_url.rstrip('/')}/api/health", timeout=5)
        if health.status_code != 200:
            print(f"API preflight failed with HTTP {health.status_code}. Start Flask, then rerun this script.")
            return 1
    except requests.RequestException:
        print(f"API preflight failed: {args.base_url} is not reachable.")
        print("Start it in another VS Code terminal with:")
        print("  & '.venv\\Scripts\\python.exe' backend\\app.py")
        return 1

    print("Phase 5 live verification. Passwords are entered privately and are not displayed or saved.")
    credentials = [("admin", "ADMIN"), ("analyst", "ANALYST"), ("officer", "OFFICER")]
    actors = []
    for username, role in credentials:
        password = getpass(f"Enter existing {role.lower()} application password for '{username}': ")
        actor = login(args.base_url, username, password, checks)
        if actor:
            actors.append(actor)
    by_role = {actor.name: actor for actor in actors}
    if len(by_role) != 3:
        print("Cannot continue: all three application logins are required for live verification.")
        return 1

    try:
        verify_unauthorized(args.base_url, checks)
        verify_endpoint_access(args.base_url, actors, checks)
        verify_dashboard_and_filters(args.base_url, by_role["ADMIN"], by_role["OFFICER"], checks)
        verify_results(args.base_url, by_role["ANALYST"], checks)
        verify_csrf_and_rate_limit(args.base_url, by_role["ADMIN"], checks)
        direct_oracle_checks(checks, actors)
    finally:
        revoke_test_sessions(args.base_url, actors)

    print("\nEndpoint timing output above excludes login timing and reports warmed request calls after authentication.")
    print("This verification script creates only temporary web sessions and revokes all sessions created by this run.")
    return checks.summary()


if __name__ == "__main__":
    sys.exit(main())
