"""Additional live Phase 7 API security checks; passwords are never stored."""

import argparse
import getpass
import requests


def check(label, condition, counts):
    counts["passed" if condition else "failed"] += 1
    print(("PASS" if condition else "FAIL") + " - " + label)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-url", default="http://localhost:5000")
    args = parser.parse_args()
    base = args.base_url.rstrip("/")
    counts = {"passed": 0, "failed": 0}
    session = requests.Session()
    password = getpass.getpass("ADMIN password for admin: ")
    login = session.post(base + "/api/auth/login", json={"username": "admin", "password": password}, timeout=45)
    check("ADMIN login", login.status_code == 200, counts)
    if login.status_code != 200:
        print("Cannot continue without ADMIN authentication.")
        return 1
    csrf = session.cookies.get("hehe_csrf") or ""
    endpoint = base + "/api/ai/ask"
    valid = {"question": "Which districts have the highest sample percentages?"}
    check("invalid CSRF rejected", session.post(endpoint, json=valid, headers={"X-CSRF-Token": "invalid"}, timeout=45).status_code == 403, counts)
    check("disallowed origin rejected", session.post(endpoint, json=valid, headers={"X-CSRF-Token": csrf, "Origin": "https://unauthorized.example"}, timeout=45).status_code == 403, counts)
    check("empty question rejected", session.post(endpoint, json={"question": ""}, headers={"X-CSRF-Token": csrf}, timeout=45).status_code == 400, counts)
    check("oversized question rejected", session.post(endpoint, json={"question": "x" * 501}, headers={"X-CSRF-Token": csrf}, timeout=45).status_code == 400, counts)
    check("malformed input rejected", session.post(endpoint, json=["not", "an", "object"], headers={"X-CSRF-Token": csrf}, timeout=45).status_code == 400, counts)
    rate_limited = False
    for _ in range(30):
        response = session.post(endpoint, json={"question": "unsupported question"}, headers={"X-CSRF-Token": csrf}, timeout=45)
        if response.status_code == 429:
            rate_limited = True
            break
    check("AI rate limiting enforced", rate_limited, counts)
    print(f"Summary: {counts['passed']} passed, {counts['failed']} failed")
    return 1 if counts["failed"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
