"""Flask API for the Hehe n'ubusinzi Rwanda project."""

from datetime import datetime, timedelta, timezone
import secrets
from collections import defaultdict
import time

from flask import Flask, g, jsonify, request
from flask_cors import CORS

from auth import (
    SESSION_COOKIE,
    authenticate_request,
    login_user,
    logout_user,
    oracle_code,
    require_authentication,
    require_district,
    require_role,
    require_roles,
    require_csrf,
    CSRF_COOKIE,
)
from config import allowed_origin, cookie_secure, flask_secret_key, login_rate_limit, login_rate_window_seconds, ai_question_max_length, ai_rate_limit, ai_rate_window_seconds
from dashboard import get_dashboard
from statistics import get_districts, get_demographics, get_history, get_predictions
import management
from ai_assistant import answer_question
from ai_security import require_ai_roles
from ollama_client import start_preload, status as ollama_status

_login_attempts = defaultdict(list)
_ai_attempts = defaultdict(list)


def create_app() -> Flask:
    app = Flask(__name__)
    app.config["SECRET_KEY"] = flask_secret_key()
    app.config["SESSION_COOKIE_SECURE"] = cookie_secure()
    origin = allowed_origin()
    CORS(
        app,
        resources={r"/api/*": {"origins": [origin]}},
        supports_credentials=True,
    )

    @app.before_request
    def validate_origin_for_state_changes():
        if request.method in {"POST", "PUT", "PATCH", "DELETE"}:
            origin = request.headers.get("Origin")
            if origin and origin != allowed_origin():
                return jsonify({"error": "Request origin is not allowed."}), 403
        return None

    @app.get("/api/health")
    def health():
        return jsonify({"status": "ok", "service": "hehe-rwanda-api"}), 200

    @app.get("/api/ai/availability")
    @require_ai_roles("ADMIN", "ANALYST")
    def ai_availability():
        start_preload()
        current = ollama_status()
        return jsonify({**current, "scope": "approved aggregate views only"}), 200

    @app.post("/api/ai/ask")
    @require_ai_roles("ADMIN", "ANALYST")
    @require_csrf
    def ai_ask():
        now = datetime.now(timezone.utc).timestamp()
        key = request.remote_addr or "unknown"
        _ai_attempts[key] = [stamp for stamp in _ai_attempts[key] if stamp > now - ai_rate_window_seconds()]
        if len(_ai_attempts[key]) >= ai_rate_limit():
            return jsonify({"error": "AI request rate limit reached. Try again later."}), 429
        payload = request.get_json(silent=True)
        question = payload.get("question") if isinstance(payload, dict) else None
        if not isinstance(question, str) or not question.strip():
            return jsonify({"error": "A question is required."}), 400
        question = question.strip()
        if len(question) > ai_question_max_length():
            return jsonify({"error": f"Question must contain at most {ai_question_max_length()} characters."}), 400
        if any(ord(char) < 32 and char not in "\t\n" for char in question):
            return jsonify({"error": "The question contains invalid control characters."}), 400
        _ai_attempts[key].append(now)
        try:
            started = time.perf_counter()
            result = answer_question(question)
            result["timing_ms"] = round((time.perf_counter() - started) * 1000, 1)
            result.pop("telemetry", None)
            return jsonify(result), 200
        except Exception:
            return jsonify({"error": "The AI assistant could not retrieve the approved statistical data."}), 503

    @app.post("/api/auth/login")
    def login():
        payload = request.get_json(silent=True) or {}
        username = payload.get("username")
        password = payload.get("password")
        if not isinstance(username, str) or not isinstance(password, str) or not username.strip() or not password:
            return jsonify({"error": "Username and password are required."}), 400
        now = datetime.now(timezone.utc).timestamp()
        key = f"{request.remote_addr or 'unknown'}:{username.strip().lower()}"
        _login_attempts[key] = [t for t in _login_attempts[key] if t > now - login_rate_window_seconds()]
        if len(_login_attempts[key]) >= login_rate_limit():
            return jsonify({"error": "Too many sign-in attempts. Try again later."}), 429
        try:
            user, token, expires_at = login_user(username, password)
        except Exception as error:
            _login_attempts[key].append(now)
            if oracle_code(error) in {20012, 20003, -20012, -20003}:
                return jsonify({"error": "Invalid username or password."}), 401
            return jsonify({"error": "Authentication service unavailable."}), 503
        response = jsonify({"user": user})
        response.set_cookie(
            SESSION_COOKIE,
            token,
            httponly=True,
            secure=app.config["SESSION_COOKIE_SECURE"],
            samesite="Lax",
            max_age=int(timedelta(hours=8).total_seconds()),
        )
        response.set_cookie(CSRF_COOKIE, secrets.token_urlsafe(32), httponly=False, secure=app.config["SESSION_COOKIE_SECURE"], samesite="Lax", max_age=28800)
        return response, 200

    @app.post("/api/auth/logout")
    @require_csrf
    def logout():
        try:
            logout_user(request.cookies.get(SESSION_COOKIE))
        except Exception:
            return jsonify({"error": "Authentication service unavailable."}), 503
        response = jsonify({"status": "ok"})
        response.delete_cookie(SESSION_COOKIE, httponly=True, secure=app.config["SESSION_COOKIE_SECURE"], samesite="Lax")
        response.delete_cookie(CSRF_COOKIE, secure=app.config["SESSION_COOKIE_SECURE"], samesite="Lax")
        return response, 200

    def statistics_response(loader):
        try:
            user = dict(g.current_user)
            user["_connection"] = g.auth_connection
            return jsonify(loader(user)), 200
        except PermissionError:
            return jsonify({"error": "You are not authorized for these statistics."}), 403
        except ValueError as error:
            return jsonify({"error": str(error)}), 400
        except Exception:
            return jsonify({"error": "Statistical data is temporarily unavailable."}), 503

    def management_response(loader, commit=False):
        try:
            result = loader(g.current_user, g.auth_connection)
            if commit:
                g.auth_connection.commit()
            return jsonify(result if result is not None else {"status": "ok"}), 200
        except ValueError as error:
            g.auth_connection.rollback()
            return jsonify({"error": str(error)}), 400
        except Exception as error:
            g.auth_connection.rollback()
            code = oracle_code(error)
            normalized_code = abs(code) if code is not None else None
            if normalized_code in {20004, 20005}:
                return jsonify({"error": "You are not authorized for this operation."}), 403
            if normalized_code in {20301, 20302, 20303, 20304, 20305, 20306, 20307, 20308, 20008, 20014, 20015, 20016, 20017}:
                return jsonify({"error": "The requested management operation was rejected."}), 409
            return jsonify({"error": "Management operation is temporarily unavailable."}), 503

    @app.get("/api/alerts")
    @require_authentication
    def alerts():
        return management_response(lambda user, connection: management.list_alerts(user, connection))

    @app.get("/api/warnings")
    @require_authentication
    def warnings():
        return management_response(lambda user, connection: management.list_warnings(user, connection))

    @app.post("/api/alerts/<int:alert_id>/acknowledge")
    @require_csrf
    @require_authentication
    def acknowledge_alert(alert_id):
        return management_response(lambda user, connection: management.call_management(connection, "acknowledge_alert", [alert_id]), True)

    @app.post("/api/alerts/<int:alert_id>/close")
    @require_csrf
    @require_authentication
    def close_alert(alert_id):
        return management_response(lambda user, connection: management.call_management(connection, "close_alert", [alert_id]), True)

    @app.post("/api/alerts/bulk-acknowledge")
    @require_csrf
    @require_authentication
    def bulk_acknowledge_alerts():
        payload = request.get_json(silent=True) or {}
        try:
            district_id = int(payload.get("district_id"))
        except (TypeError, ValueError):
            return jsonify({"error": "district_id must be a whole number."}), 400
        return management_response(lambda user, connection: management.call_management(connection, "acknowledge_district_alerts", [district_id]), True)

    @app.post("/api/alerts/<int:alert_id>/warnings")
    @require_csrf
    @require_authentication
    def issue_warning(alert_id):
        payload = request.get_json(silent=True) or {}
        message = payload.get("message")
        if not isinstance(message, str) or not message.strip() or len(message.strip()) > 1000:
            return jsonify({"error": "Warning message must contain 1 to 1000 characters."}), 400
        return management_response(lambda user, connection: management.call_management(connection, "issue_warning", [alert_id, message.strip()]), True)

    @app.post("/api/warnings/<int:warning_id>/withdraw")
    @require_csrf
    @require_authentication
    def withdraw_warning(warning_id):
        return management_response(lambda user, connection: management.call_management(connection, "withdraw_warning", [warning_id]), True)

    @app.get("/api/thresholds")
    @require_role("ADMIN")
    def thresholds():
        return management_response(lambda user, connection: management.list_thresholds(connection))

    @app.put("/api/thresholds/<string:name>")
    @require_csrf
    @require_role("ADMIN")
    def update_threshold(name):
        payload = request.get_json(silent=True) or {}
        value = payload.get("value")
        if name not in {"DISTRICT_PREVALENCE", "NATIONAL_CONSUMPTION"} or not isinstance(value, (int, float)) or isinstance(value, bool):
            return jsonify({"error": "Invalid threshold."}), 400
        return management_response(lambda user, connection: management.call_management(connection, "set_threshold", [name, value]), True)

    @app.get("/api/admin/users")
    @require_role("ADMIN")
    def users():
        return management_response(lambda user, connection: management.list_users(connection))

    @app.post("/api/admin/users")
    @require_csrf
    @require_role("ADMIN")
    def create_user():
        payload = request.get_json(silent=True) or {}
        required = [payload.get(k) for k in ("username", "password", "full_name", "role")]
        if not all(isinstance(v, str) and v.strip() for v in required):
            return jsonify({"error": "Username, password, full name and role are required."}), 400
        district = payload.get("district_id")
        if district is not None:
            try: district = int(district)
            except (TypeError, ValueError): return jsonify({"error": "district_id must be a whole number."}), 400
        if len(payload["password"]) < 12 or payload["role"] not in {"ADMIN", "ANALYST", "OFFICER"}:
            return jsonify({"error": "Invalid account data."}), 400
        return management_response(lambda user, connection: management.call_security(connection, "create_user", [payload["username"], payload["password"], payload["full_name"], payload["role"], district]), True)

    @app.patch("/api/admin/users/<string:username>/status")
    @require_csrf
    @require_role("ADMIN")
    def update_user_status(username):
        payload = request.get_json(silent=True) or {}
        status = payload.get("status")
        if status not in {"ACTIVE", "INACTIVE"}: return jsonify({"error": "Invalid account status."}), 400
        return management_response(lambda user, connection: management.call_security(connection, "set_user_status", [username, status]), True)

    @app.patch("/api/admin/users/<string:username>/access")
    @require_csrf
    @require_role("ADMIN")
    def update_user_access(username):
        payload = request.get_json(silent=True) or {}
        role = payload.get("role"); district = payload.get("district_id")
        if role not in {"ADMIN", "ANALYST", "OFFICER"}: return jsonify({"error": "Invalid role."}), 400
        if district is not None:
            try: district = int(district)
            except (TypeError, ValueError): return jsonify({"error": "district_id must be a whole number."}), 400
        return management_response(lambda user, connection: management.call_security(connection, "set_user_access", [username, role, district]), True)

    @app.post("/api/admin/users/<string:username>/reset-password")
    @require_csrf
    @require_role("ADMIN")
    def reset_password(username):
        payload = request.get_json(silent=True) or {}
        password = payload.get("password")
        if not isinstance(password, str) or len(password) < 12: return jsonify({"error": "Password must contain at least 12 characters."}), 400
        return management_response(lambda user, connection: management.call_security(connection, "reset_password", [username, password]), True)

    @app.get("/api/admin/audit")
    @require_role("ADMIN")
    def audit_history():
        return management_response(lambda user, connection: management.list_audit(connection))

    @app.get("/api/admin/load-history")
    @require_role("ADMIN")
    def load_history():
        return management_response(lambda user, connection: management.list_loads(connection))

    @app.get("/api/statistics/districts")
    @require_authentication
    def district_statistics(): return statistics_response(get_districts)

    @app.get("/api/statistics/age")
    @require_authentication
    def age_statistics(): return statistics_response(lambda user: get_demographics(user)["age"])

    @app.get("/api/statistics/gender")
    @require_authentication
    def gender_statistics(): return statistics_response(lambda user: get_demographics(user)["gender"])

    @app.get("/api/statistics/residence")
    @require_authentication
    def residence_statistics(): return statistics_response(lambda user: get_demographics(user)["residence"])

    @app.get("/api/statistics/weighted")
    @require_authentication
    def weighted_statistics(): return statistics_response(lambda user: get_demographics(user)["weighted"])

    @app.get("/api/statistics/history")
    @require_authentication
    def history_statistics(): return statistics_response(get_history)

    @app.get("/api/predictions")
    @require_roles("ADMIN", "ANALYST")
    def predictions(): return statistics_response(get_predictions)

    @app.get("/api/auth/me")
    @require_authentication
    def me():
        return jsonify({"user": g.current_user}), 200

    @app.get("/api/dashboard")
    @require_authentication
    def dashboard():
        try:
            payload = get_dashboard(g.current_user, g.get("auth_connection"))
            payload["user"] = g.current_user
            return jsonify(payload), 200
        except Exception:
            return jsonify({"error": "Dashboard data is temporarily unavailable."}), 503

    @app.get("/api/admin/access")
    @require_role("ADMIN")
    def admin_access():
        return jsonify({"authorized": True}), 200

    @app.get("/api/district/<int:district_id>/access")
    @require_district
    def district_access(district_id: int):
        return jsonify({"authorized": True, "district_id": district_id}), 200

    start_preload()
    return app


app = create_app()


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=False)
