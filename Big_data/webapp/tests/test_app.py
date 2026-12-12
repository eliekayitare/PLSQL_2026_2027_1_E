import sys
from pathlib import Path

from flask import session

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from ai_chatbot import OllamaError
from webapp import app as web_module


def test_login_page_has_form_and_csrf_token():
    client = web_module.app.test_client()
    response = client.get("/login")
    assert response.status_code == 200
    assert b'name="csrf_token"' in response.data
    assert b'name="username"' in response.data


def test_dashboard_requires_login():
    client = web_module.app.test_client()
    response = client.get("/dashboard")
    assert response.status_code == 302
    assert "/login" in response.headers["Location"]


def test_role_guard_blocks_landholder_from_staff_reports(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "LANDHOLDER"},
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 1
        browser_session["role"] = "LANDHOLDER"
        browser_session["display_name"] = "Example"
    response = client.get("/reports")
    assert response.status_code == 403


def test_dashboard_renders_aggregated_records(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "ADMIN"},
    )
    responses = [
        [{"district_name": "Example", "parcel_count": 10,
          "gap_parcel_count": 7, "gap_percent": 70}],
        [{"land_right_type": "Customary", "parcel_count": 10,
          "unregistered_count": 5}],
        [{"current_status": "UNREGISTERED", "parcel_count": 7}],
    ]
    monkeypatch.setattr(
        web_module, "query_rows", lambda _sql, _binds=None: responses.pop(0)
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 3
        browser_session["role"] = "ADMIN"
        browser_session["display_name"] = "Example Admin"
    response = client.get("/dashboard")
    assert response.status_code == 200
    assert b"Example" in response.data
    assert b"70.0%" in response.data


def test_post_requires_csrf_token(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "LANDHOLDER"},
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 1
        browser_session["role"] = "LANDHOLDER"
        browser_session["display_name"] = "Example"
    response = client.post("/logout")
    assert response.status_code == 400


def test_assistant_requires_login():
    client = web_module.app.test_client()
    response = client.get("/assistant")
    assert response.status_code == 302
    assert "/login" in response.headers["Location"]


def test_admin_pages_are_role_gated(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "OFFICER"},
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 2
        browser_session["role"] = "OFFICER"
        browser_session["display_name"] = "Example Officer"
    assert client.get("/admin/accounts").status_code == 403
    assert client.get("/admin/settings").status_code == 403


def test_dispute_page_is_role_gated(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "LANDHOLDER"},
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 1
        browser_session["role"] = "LANDHOLDER"
        browser_session["display_name"] = "Example Landholder"
    assert client.get("/officer/disputes").status_code == 403


def test_analytics_renders_data_quality_and_model_comparison(monkeypatch):
    roles = iter([
        {"role_name": "ADMIN"},
        {
            "staging_rows": 12,
            "unique_parcel_ids": 10,
            "duplicate_extra_rows": 2,
            "incomplete_core_rows": 1,
            "clean_rows": 9,
            "rejected_rows": 3,
            "loaded_parcels": 8,
        },
    ])
    monkeypatch.setattr(web_module, "query_one", lambda *_args: next(roles))
    responses = [
        [{"current_status": "UNREGISTERED", "parcel_count": 8}],
        [{"district_name": "Example", "parcel_count": 8,
          "gap_parcel_count": 6, "gap_percent": 75}],
        [{"land_right_type": "Customary", "parcel_count": 8,
          "unregistered_count": 4}],
        [
            {"district_name": "Example", "prediction_year": 2025,
             "baseline_share": 0.6, "linear_share": 0.5,
             "baseline_rmse": 0.2, "model_rmse": 0.1},
            {"district_name": "Sample", "prediction_year": 2025,
             "baseline_share": 0.5, "linear_share": 0.7,
             "baseline_rmse": 0.1, "model_rmse": 0.2},
        ],
    ]
    monkeypatch.setattr(
        web_module, "query_rows", lambda *_args: responses.pop(0)
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 3
        browser_session["role"] = "ADMIN"
        browser_session["display_name"] = "Example Admin"
    response = client.get("/analytics")
    assert response.status_code == 200
    assert b"RAW STAGING ROWS" in response.data
    assert b"12" in response.data
    assert b"EXPLORATORY DATA ANALYSIS" in response.data
    assert b"Last-observation baseline vs linear regression" in response.data
    assert b"Baseline" in response.data
    assert b"15.0%" in response.data
    assert b"Download Jupyter notebook" in response.data


def test_analysis_notebook_download_is_role_gated(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "ADMIN"},
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 3
        browser_session["role"] = "ADMIN"
        browser_session["display_name"] = "Example Admin"
    response = client.get("/analysis-notebook")
    assert response.status_code == 200
    assert "attachment" in response.headers["Content-Disposition"]
    assert b"Manual EDA, ML, and Local AI" in response.data


def test_landholder_cannot_download_analysis_notebook(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "LANDHOLDER"},
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 1
        browser_session["role"] = "LANDHOLDER"
        browser_session["display_name"] = "Example Landholder"
    assert client.get("/analysis-notebook").status_code == 403


def test_landholder_cannot_open_analytics(monkeypatch):
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "LANDHOLDER"},
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 1
        browser_session["role"] = "LANDHOLDER"
        browser_session["display_name"] = "Example Landholder"
    assert client.get("/analytics").status_code == 403


def test_assistant_uses_dedicated_read_only_account(monkeypatch):
    class FakeConnection:
        def __enter__(self):
            return self

        def __exit__(self, *_args):
            return False

    connect_args = []
    monkeypatch.setattr(web_module, "ai_oracle_config", lambda: {
        "user": "read_only_ai",
    })
    monkeypatch.setattr(
        web_module.oracledb, "connect",
        lambda **kwargs: connect_args.append(kwargs) or FakeConnection(),
    )
    monkeypatch.setattr(
        "ai_chatbot.answer",
        lambda question, _connection: "A safe aggregate answer.",
    )
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 1
        browser_session["role"] = "LANDHOLDER"
        browser_session["display_name"] = "Example"
        browser_session["csrf_token"] = "test-token"
    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "LANDHOLDER"},
    )
    response = client.post(
        "/assistant",
        data={"csrf_token": "test-token", "question": "district gap?"},
    )
    assert response.status_code == 200
    assert b"A safe aggregate answer." in response.data
    assert b"YOU ASKED" in response.data
    assert b"district gap?" in response.data
    assert b"PROJECT ASSISTANT" in response.data
    assert connect_args == [{"user": "read_only_ai"}]


def test_assistant_reports_local_model_unavailable(monkeypatch):
    class FakeConnection:
        def __enter__(self):
            return self

        def __exit__(self, *_args):
            return False

    monkeypatch.setattr(
        web_module, "query_one",
        lambda _sql, _binds=None: {"role_name": "LANDHOLDER"},
    )
    monkeypatch.setattr(
        web_module.oracledb, "connect",
        lambda **_kwargs: FakeConnection(),
    )

    def unavailable(_question, _connection):
        raise OllamaError(
            "The local Ollama service could not be reached."
        )

    monkeypatch.setattr("ai_chatbot.answer", unavailable)
    client = web_module.app.test_client()
    with client.session_transaction() as browser_session:
        browser_session["user_id"] = 1
        browser_session["role"] = "LANDHOLDER"
        browser_session["display_name"] = "Example"
        browser_session["csrf_token"] = "test-token"
    response = client.post(
        "/assistant",
        data={"csrf_token": "test-token", "question": "district gap?"},
    )
    assert response.status_code == 200
    assert b"The local Ollama service could not be reached." in response.data
