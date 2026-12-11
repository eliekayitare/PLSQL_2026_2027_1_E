"""Manual Phase 6 live verification.

Run from a separate VS Code terminal. Passwords are entered with getpass and
are never printed or saved. Authorized mutation procedure checks run inside a
single Oracle transaction and roll back; the API mutation checks use denied,
CSRF-failure, validation-failure, and invalid-transition cases so permanent
alerts, warnings, thresholds, and users are not changed.
"""

from __future__ import annotations

import argparse
import os
import sys
from getpass import getpass
from pathlib import Path

import requests

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tests"))
from phase5_live_integration import Checks, Actor, login, request_json, revoke_test_sessions  # noqa: E402

try:
    import oracledb
    from dotenv import load_dotenv
except ImportError:
    oracledb = None
    load_dotenv = None

if load_dotenv:
    load_dotenv(ROOT / "backend" / ".env")


def api_security_checks(base_url, actors, checks):
    admin = next(a for a in actors if a.name == "ADMIN")
    analyst = next(a for a in actors if a.name == "ANALYST")
    officer = next(a for a in actors if a.name == "OFFICER")
    response, alerts, _ = request_json(admin.session, base_url, "/api/alerts")
    checks.ok(response.status_code == 200, "administrator can read alerts")
    response, warnings, _ = request_json(admin.session, base_url, "/api/warnings")
    checks.ok(response.status_code == 200, "administrator can read warnings")
    response, officer_alerts, _ = request_json(officer.session, base_url, "/api/alerts")
    checks.ok(response.status_code == 200, "officer can read authorized alerts")
    if response.status_code == 200:
        checks.ok(all(row["district_id"] == officer.user["district_id"] for row in officer_alerts), "officer alert list is district-scoped")
    for path in ("/api/thresholds", "/api/admin/users", "/api/admin/audit", "/api/admin/load-history"):
        checks.ok(analyst.session.get(base_url.rstrip("/") + path, timeout=30).status_code == 403, f"analyst denied {path}")
        checks.ok(officer.session.get(base_url.rstrip("/") + path, timeout=30).status_code == 403, f"officer denied {path}")
    if alerts:
        alert_id = alerts[0]["alert_id"]
        response = admin.session.post(f"{base_url.rstrip('/')}/api/alerts/{alert_id}/acknowledge", timeout=30)
        checks.ok(response.status_code == 403, "missing CSRF token rejected for alert mutation")
        response = analyst.session.post(f"{base_url.rstrip('/')}/api/alerts/{alert_id}/acknowledge", headers={"X-CSRF-Token": analyst.session.cookies.get("hehe_csrf")}, timeout=30)
        checks.ok(response.status_code == 403, "analyst alert mutation denied")
        response = officer.session.post(f"{base_url.rstrip('/')}/api/alerts/{alert_id}/acknowledge", headers={"X-CSRF-Token": officer.session.cookies.get("hehe_csrf")}, timeout=30)
        checks.ok(response.status_code == 403, "officer unauthorized-district mutation denied")
    response = admin.session.post(f"{base_url.rstrip('/')}/api/alerts/1/warnings", json={"message": ""}, headers={"X-CSRF-Token": admin.session.cookies.get("hehe_csrf")}, timeout=30)
    checks.ok(response.status_code == 400, "invalid warning message rejected")


def oracle_rollback_checks(actors, temporary_password, checks):
    if oracledb is None or not os.getenv("ORACLE_PASSWORD"):
        checks.skip("ORACLE_PASSWORD/python-oracledb unavailable for rollback-safe package checks")
        return
    connection = None
    try:
        connection = oracledb.connect(user=os.getenv("ORACLE_USER", "HEHE_RW"), password=os.getenv("ORACLE_PASSWORD"), dsn=os.getenv("ORACLE_DSN", "localhost:1521/XEPDB1"))
        cursor = connection.cursor()
        cursor.execute("select user, upper(sys_context('USERENV','SERVICE_NAME')) from dual")
        identity = cursor.fetchone()
        checks.ok(identity[0] == "HEHE_RW" and identity[1].startswith("XEPDB1"), "Oracle migration test target is HEHE_RW/XEPDB1")
        cursor.execute("select min(alert_id) from alerts where alert_type='FORECAST'")
        forecast_id = cursor.fetchone()[0]
        cursor.execute("select min(alert_id) from alerts where alert_type='DISTRICT'")
        district_alert = cursor.fetchone()[0]
        cursor.execute("select district_id from app_users where username='officer'")
        officer_district = cursor.fetchone()[0]
        for actor in actors:
            cursor.callproc("pkg_rw_security.login", [actor.username, actor.password])
            if actor.name == "ADMIN":
                cursor.execute("savepoint phase6_mutation_test")
                cursor.execute("update alerts set status='OPEN' where alert_id=:id", id=forecast_id)
                cursor.callproc("pkg_rw_management.acknowledge_alert", [forecast_id])
                cursor.callproc("pkg_rw_management.close_alert", [forecast_id])
                checks.ok(True, "administrator national alert transition succeeded in rollback test")
                cursor.execute("rollback to phase6_mutation_test")
            elif actor.name == "OFFICER":
                try:
                    cursor.callproc("pkg_rw_management.acknowledge_alert", [forecast_id])
                    checks.ok(False, "officer national alert mutation denied")
                except Exception:
                    checks.ok(True, "officer national alert mutation denied")
                try:
                    cursor.callproc("pkg_rw_management.acknowledge_district_alerts", [officer_district])
                    checks.ok(True, "officer assigned-district bulk authorization accepted")
                except Exception:
                    checks.ok(False, "officer assigned-district bulk authorization accepted")
            else:
                try:
                    cursor.callproc("pkg_rw_management.acknowledge_alert", [district_alert])
                    checks.ok(False, "analyst alert mutation denied")
                except Exception:
                    checks.ok(True, "analyst alert mutation denied")
            cursor.callproc("pkg_rw_security.logout")
        admin = next(a for a in actors if a.name == "ADMIN")
        cursor.callproc("pkg_rw_security.login", [admin.username, admin.password])
        cursor.execute("savepoint phase6_security_test")
        cursor.callproc("pkg_rw_security.create_user", ["phase6_temp_user", temporary_password, "Phase 6 Temporary User", "OFFICER", 12])
        cursor.execute("select user_id from app_users where username='phase6_temp_user'")
        temporary_id = cursor.fetchone()[0]
        cursor.execute("select count(*) from audit_log where action='CREATE_USER' and record_id=:id", id=temporary_id)
        checks.ok(cursor.fetchone()[0] >= 1, "account creation creates an audit record")
        cursor.callproc("pkg_rw_security.set_user_access", ["phase6_temp_user", "ANALYST", None])
        cursor.callproc("pkg_rw_security.set_user_status", ["phase6_temp_user", "INACTIVE"])
        checks.ok(True, "role, district and status administration succeeds for a temporary account")
        try:
            cursor.callproc("pkg_rw_security.set_user_status", [admin.username, "INACTIVE"])
            checks.ok(False, "administrator self-deactivation is denied")
        except Exception:
            checks.ok(True, "administrator self-deactivation is denied")
        try:
            cursor.callproc("pkg_rw_security.set_user_access", [admin.username, "ANALYST", None])
            checks.ok(False, "administrator self-demotion is denied")
        except Exception:
            checks.ok(True, "administrator self-demotion is denied")
        cursor.execute("rollback to phase6_security_test")
        cursor.callproc("pkg_rw_security.logout")
        connection.rollback()
    except Exception as error:
        checks.ok(False, f"rollback-safe Oracle management checks completed ({type(error).__name__})")
    finally:
        if connection is not None:
            connection.rollback()
            connection.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-url", default=os.getenv("PHASE6_API_URL", "http://127.0.0.1:5000"))
    args = parser.parse_args()
    try:
        health = requests.get(args.base_url.rstrip("/") + "/api/health", timeout=5)
        if health.status_code != 200:
            print("API health check failed.")
            return 1
    except requests.RequestException:
        print("API is not reachable. Start Flask before entering passwords.")
        return 1
    checks = Checks(); actors = []
    print("Phase 6 live verification. Passwords are private and are not displayed or saved.")
    temporary_password = getpass("Enter a temporary 12+ character password for rollback-only user tests: ")
    for username, role in (("admin", "ADMIN"), ("analyst", "ANALYST"), ("officer", "OFFICER")):
        actor = login(args.base_url, username, getpass(f"Enter existing {role.lower()} application password for '{username}': "), checks)
        if actor: actors.append(actor)
    if len(actors) != 3:
        print("All three application logins are required.")
        return 1
    try:
        api_security_checks(args.base_url, actors, checks)
        oracle_rollback_checks(actors, temporary_password, checks)
    finally:
        revoke_test_sessions(args.base_url, actors)
    return checks.summary()


if __name__ == "__main__":
    raise SystemExit(main())
