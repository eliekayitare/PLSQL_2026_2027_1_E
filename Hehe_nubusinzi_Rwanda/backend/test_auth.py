from types import SimpleNamespace

import auth
import app as app_module


def user(username, role, district_id=None):
    return {
        "user_id": 1,
        "username": username,
        "full_name": f"{username.title()} User",
        "role": role,
        "district_id": district_id,
        "district_name": "Gasabo" if district_id == 12 else None,
    }


def oracle_failure(code):
    return Exception(SimpleNamespace(code=code))


def test_successful_role_logins_and_safe_response(monkeypatch):
    app = app_module.create_app()
    for account, role, district in [("admin", "ADMIN", None), ("analyst", "ANALYST", None), ("officer", "OFFICER", 12)]:
        expected = user(account, role, district)
        monkeypatch.setattr(app_module, "login_user", lambda *_args, expected=expected: (expected, "a" * 64, None))
        response = app.test_client().post("/api/auth/login", json={"username": account, "password": "private"})
        assert response.status_code == 200
        assert response.json["user"] == expected
        assert "password" not in response.get_data(as_text=True).lower()
        assert response.headers["Set-Cookie"].startswith("hehe_session=")


def test_invalid_and_unknown_credentials_are_rejected(monkeypatch):
    app = app_module.create_app()
    monkeypatch.setattr(app_module, "login_user", lambda *_args: (_ for _ in ()).throw(oracle_failure(-20012)))
    for credentials in [{"username": "admin", "password": "wrong"}, {"username": "unknown", "password": "wrong"}]:
        response = app.test_client().post("/api/auth/login", json=credentials)
        assert response.status_code == 401
        assert response.json == {"error": "Invalid username or password."}


def test_missing_authentication_is_rejected():
    response = app_module.create_app().test_client().get("/api/auth/me")
    assert response.status_code == 401


def test_authenticated_user_information_and_session_isolation(monkeypatch):
    app = app_module.create_app()
    current = {"value": user("admin", "ADMIN")}
    monkeypatch.setattr(auth, "authenticate_request", lambda *_args: current["value"])
    client = app.test_client()
    assert client.get("/api/auth/me").json["user"]["role"] == "ADMIN"
    current["value"] = user("analyst", "ANALYST")
    assert client.get("/api/auth/me").json["user"]["role"] == "ANALYST"


def test_role_and_district_restrictions(monkeypatch):
    app = app_module.create_app()
    monkeypatch.setattr(auth, "authenticate_request", lambda *_args: user("analyst", "ANALYST"))
    client = app.test_client()
    assert client.get("/api/admin/access").status_code == 403
    monkeypatch.setattr(auth, "authenticate_request", lambda *_args: user("officer", "OFFICER", 12))
    assert client.get("/api/district/11/access").status_code == 403
    assert client.get("/api/district/12/access").status_code == 200


def test_logout_invalidates_cookie_and_calls_oracle(monkeypatch):
    app = app_module.create_app()
    seen = []
    monkeypatch.setattr(app_module, "logout_user", lambda token: seen.append(token))
    client = app.test_client()
    client.set_cookie("hehe_session", "token")
    client.set_cookie("hehe_csrf", "csrf")
    response = client.post("/api/auth/logout", headers={"X-CSRF-Token": "csrf"})
    assert response.status_code == 200
    assert seen == ["token"]
    assert "Max-Age=0" in response.headers["Set-Cookie"]


def test_invalid_or_expired_session_is_rejected(monkeypatch):
    app = app_module.create_app()
    monkeypatch.setattr(auth, "authenticate_request", lambda *_args: (_ for _ in ()).throw(PermissionError()))
    assert app.test_client().get("/api/auth/me").status_code == 401


def test_logout_requires_dedicated_csrf_token(monkeypatch):
    app = app_module.create_app()
    monkeypatch.setattr(app_module, "logout_user", lambda _token: None)
    client = app.test_client()
    client.set_cookie("hehe_session", "token")
    assert client.post("/api/auth/logout").status_code == 403
    client.set_cookie("hehe_csrf", "csrf")
    assert client.post("/api/auth/logout", headers={"X-CSRF-Token": "wrong"}).status_code == 403


def test_login_rate_limit_is_configurable(monkeypatch):
    app = app_module.create_app()
    monkeypatch.setattr(app_module, "login_rate_limit", lambda: 2)
    monkeypatch.setattr(app_module, "login_rate_window_seconds", lambda: 300)
    monkeypatch.setattr(app_module, "login_user", lambda *_args: (_ for _ in ()).throw(oracle_failure(-20012)))
    client = app.test_client()
    payload = {"username": "rate-limit-user", "password": "wrong"}
    assert client.post("/api/auth/login", json=payload).status_code == 401
    assert client.post("/api/auth/login", json=payload).status_code == 401
    assert client.post("/api/auth/login", json=payload).status_code == 429


def test_health_endpoint_remains_available():
    response = app_module.create_app().test_client().get("/api/health")
    assert response.status_code == 200
    assert response.json["status"] == "ok"
