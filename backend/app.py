
import os
from pathlib import Path
from collections import Counter
import csv
import math

from flask import (
    Flask,
    jsonify,
    send_from_directory,
    request,
    session,
    redirect,
    url_for,
    make_response,
)

from backend.oracle_service import (
    get_database_status,
    search_price_history,
)

from backend.assistant_service import answer_question
from backend.auth_service import authenticate_user


# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Flask Backend
# Author: Manzi Kevin
# ============================================================

ROOT_DIR = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT_DIR / "data" / "processed"
FRONTEND_DIR = ROOT_DIR / "frontend"

app = Flask(__name__)
app.json.sort_keys = False

# Session secret — must be set via environment variable.
_secret = os.getenv("FLASK_SECRET_KEY")
if not _secret:
    raise RuntimeError(
        "FLASK_SECRET_KEY environment variable is not set. "
        "Set it before starting the application."
    )
app.secret_key = _secret

# Secure cookie settings.
app.config.update(
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    SESSION_COOKIE_SECURE=os.getenv("FLASK_HTTPS", "false").lower() == "true",
)


# ============================================================
# DATA FILES
# ============================================================

FILES = {
    "market_summary":
        DATA_DIR / "current_market_forecast_summary_2026_2027.csv",

    "forecasts":
        DATA_DIR / "current_market_forecasts_6_months_2026_2027.csv",

    "alerts":
        DATA_DIR / "current_market_early_warning_alerts_2026_2027.csv",

    "observations":
        DATA_DIR / "current_market_observations_2026.csv",
}


# ============================================================
# AUTHENTICATION HELPERS
# ============================================================

def _is_authenticated() -> bool:
    return bool(session.get("user_id"))


def _login_required_page():
    """Redirect browser requests to /login."""
    return redirect(url_for("login_page"))


def _login_required_api():
    """Return 401 JSON for API requests."""
    return jsonify({
        "success": False,
        "error": "Authentication required.",
    }), 401


def _safe_redirect(target: str) -> str:
    """Allow only relative redirects to prevent open-redirect attacks."""
    if target and target.startswith("/") and not target.startswith("//"):
        return target
    return "/"


# ============================================================
# CSV DATA FUNCTIONS
# ============================================================

def load_csv(file_key):
    file_path = FILES.get(file_key)

    if file_path is None:
        raise ValueError(f"Unknown data file: {file_key}")

    if not file_path.exists():
        raise FileNotFoundError(
            f"Required data file not found: {file_path}"
        )

    with file_path.open("r", newline="", encoding="utf-8-sig") as file:
        reader = csv.DictReader(file)

        if not reader.fieldnames:
            raise ValueError(
                f"The CSV file has no headers: {file_path.name}"
            )

        return list(reader)


def convert_numeric_fields(rows, fields):
    converted_rows = []

    for original_row in rows:
        row = dict(original_row)

        for field in fields:
            value = row.get(field)

            if value is None or value == "":
                row[field] = None
                continue

            try:
                number = float(value)

                if math.isfinite(number):
                    row[field] = (
                        int(number)
                        if number.is_integer()
                        else number
                    )
                else:
                    row[field] = None

            except (ValueError, TypeError):
                row[field] = None

        converted_rows.append(row)

    return converted_rows


def get_market_summaries():
    rows = load_csv("market_summary")

    numeric_fields = [
        "latest_observed_usd_price",
        "validation_rmse",
        "validation_mape_percent",
        "data_age_months_as_of_2026_12",
    ]

    return convert_numeric_fields(rows, numeric_fields)


def get_forecasts():
    rows = load_csv("forecasts")

    numeric_fields = [
        "forecast_usd_price",
        "indicative_lower",
        "indicative_upper",
        "validation_rmse",
        "data_age_months_as_of_2026_12",
    ]

    return convert_numeric_fields(rows, numeric_fields)


def get_alerts():
    rows = load_csv("alerts")

    numeric_fields = [
        "previous_projected_usd_price",
        "forecast_usd_price",
        "projected_change_percent",
        "historical_increase_samples",
        "historical_p75_percent",
        "historical_p90_percent",
        "historical_p95_percent",
        "validation_rmse",
        "data_age_months",
    ]

    return convert_numeric_fields(rows, numeric_fields)


def get_observations():
    rows = load_csv("observations")

    numeric_fields = [
        "MARKET_ID",
        "COMMODITY_ID",
        "LOCAL_PRICE",
        "USD_PRICE",
        "SOURCE_YEAR",
    ]

    return convert_numeric_fields(rows, numeric_fields)


# ============================================================
# LOGIN / LOGOUT
# ============================================================

@app.get("/login")
def login_page():
    if _is_authenticated():
        return redirect("/")

    return send_from_directory(FRONTEND_DIR, "login.html")


@app.post("/login")
def login_submit():
    data = request.get_json(silent=True) or {}
    username = data.get("username", "").strip()
    password = data.get("password", "")

    if not username or not password:
        return jsonify({
            "success": False,
            "error": "Username and password are required.",
        }), 400

    user = authenticate_user(username, password)

    if user is None:
        return jsonify({
            "success": False,
            "error": "Invalid credentials or access not permitted.",
        }), 401

    # Clear any existing session before writing new identity.
    session.clear()
    session["user_id"] = user["user_id"]
    session["username"] = user["username"]
    session["full_name"] = user["full_name"]

    return jsonify({"success": True, "redirect": "/"})


@app.post("/logout")
def logout():
    session.clear()
    response = make_response(jsonify({"success": True}))
    return response


# ============================================================
# API HEALTH  (public — no sensitive database data)
# ============================================================

@app.get("/api/health")
def api_health():
    file_status = {
        key: path.exists()
        for key, path in FILES.items()
    }

    all_available = all(file_status.values())

    return jsonify({
        "status": "healthy" if all_available else "warning",
        "project": (
            "Global Commodity Price Prediction "
            "and Early Warning System"
        ),
        "api": "Flask",
        "data_files": file_status,
        "all_files_available": all_available,
    }), 200 if all_available else 503


# ============================================================
# DASHBOARD API  (protected)
# ============================================================

@app.get("/api/dashboard")
def dashboard_data():
    if not _is_authenticated():
        return _login_required_api()

    try:
        markets = get_market_summaries()
        forecasts = get_forecasts()
        alerts = get_alerts()
        observations = get_observations()

        alert_counts = Counter(
            row.get("alert_status", "UNKNOWN")
            for row in alerts
        )

        freshness_counts = Counter(
            row.get("data_freshness", "UNKNOWN")
            for row in markets
        )

        forecast_type_counts = Counter(
            row.get("forecast_type", "UNKNOWN")
            for row in forecasts
        )

        observed_counts = Counter(
            row.get("SERIES_ID")
            for row in observations
            if row.get("RECORD_STATUS") == "OBSERVED"
        )

        market_data = []

        for market in markets:
            item = dict(market)
            item["observed_2026_count"] = (
                observed_counts.get(market["series_id"], 0)
            )
            market_data.append(item)

        return jsonify({
            "success": True,
            "project": (
                "Global Commodity Price Prediction "
                "and Early Warning System"
            ),
            "statistics": {
                "total_markets": len(markets),
                "observed_2026_records": len(observations),
                "forecast_records": len(forecasts),
                "early_warning_records": len(alerts),
            },
            "alert_summary": dict(alert_counts),
            "data_freshness_summary": dict(freshness_counts),
            "forecast_type_summary": dict(forecast_type_counts),
            "markets": market_data,
        })

    except Exception:
        app.logger.exception("Dashboard data loading failed")

        return jsonify({
            "success": False,
            "error": "Dashboard data is currently unavailable.",
        }), 500


# ============================================================
# ALL MARKETS API  (protected)
# ============================================================

@app.get("/api/markets")
def all_markets():
    if not _is_authenticated():
        return _login_required_api()

    try:
        markets = get_market_summaries()

        return jsonify({
            "success": True,
            "total": len(markets),
            "markets": markets,
        })

    except Exception:
        app.logger.exception("Market loading failed")

        return jsonify({
            "success": False,
            "error": "Market data is currently unavailable.",
        }), 500


# ============================================================
# INDIVIDUAL MARKET API  (protected)
# ============================================================

@app.get("/api/markets/<series_id>")
def market_details(series_id):
    if not _is_authenticated():
        return _login_required_api()

    try:
        markets = get_market_summaries()

        selected_market = next(
            (
                market for market in markets
                if market["series_id"] == series_id
            ),
            None,
        )

        if selected_market is None:
            return jsonify({
                "success": False,
                "error": "Market series not found.",
            }), 404

        forecasts = [
            row for row in get_forecasts()
            if row["series_id"] == series_id
        ]

        alerts = [
            row for row in get_alerts()
            if row["series_id"] == series_id
        ]

        observations = [
            row for row in get_observations()
            if row["SERIES_ID"] == series_id
            and row["RECORD_STATUS"] == "OBSERVED"
        ]

        forecasts.sort(key=lambda row: row["forecast_month"])
        alerts.sort(key=lambda row: row["forecast_month"])
        observations.sort(key=lambda row: row["OBSERVATION_MONTH"])

        return jsonify({
            "success": True,
            "market": selected_market,
            "observation_period": "2026",
            "observations": observations,
            "forecasts": forecasts,
            "alerts": alerts,
            "record_counts": {
                "observations": len(observations),
                "forecasts": len(forecasts),
                "alerts": len(alerts),
            },
        })

    except Exception:
        app.logger.exception("Market details loading failed")

        return jsonify({
            "success": False,
            "error": "Market details are currently unavailable.",
        }), 500


# ============================================================
# ORACLE READ-ONLY API  (protected)
# ============================================================

@app.get("/api/oracle/status")
def oracle_status():
    if not _is_authenticated():
        return _login_required_api()

    try:
        status = get_database_status()

        return jsonify({"success": True, **status})

    except Exception:
        app.logger.exception("Oracle status check failed")

        return jsonify({
            "success": False,
            "error": "Oracle database connection is unavailable.",
        }), 503


@app.get("/api/oracle/history")
def oracle_history():
    if not _is_authenticated():
        return _login_required_api()

    country = request.args.get("country")
    commodity = request.args.get("commodity")
    market = request.args.get("market")

    try:
        limit = int(request.args.get("limit", 20))

        if limit < 1 or limit > 100:
            return jsonify({
                "success": False,
                "error": "Limit must be between 1 and 100.",
            }), 400

        records = search_price_history(
            country=country,
            commodity=commodity,
            market=market,
            limit=limit,
        )

        return jsonify({
            "success": True,
            "source": "Oracle read-only historical database",
            "total": len(records),
            "records": records,
        })

    except ValueError as error:
        return jsonify({"success": False, "error": str(error)}), 400

    except Exception:
        app.logger.exception("Historical price search failed")

        return jsonify({
            "success": False,
            "error": "Historical price search is unavailable.",
        }), 503


# ============================================================
# ALERTS API  (protected) — full alert rows for frontend filter
# ============================================================

@app.get("/api/alerts")
def all_alerts():
    if not _is_authenticated():
        return _login_required_api()

    try:
        alerts = get_alerts()
        return jsonify({"success": True, "total": len(alerts), "alerts": alerts})
    except Exception:
        app.logger.exception("Alerts loading failed")
        return jsonify({"success": False, "error": "Alert data is currently unavailable."}), 500


# ============================================================
# ADMIN: CREATE ALERT CONFIGURATION  (protected, PL/SQL)
# Calls price_alert_config_pkg.create_config via Oracle.
# Requires MANAGE_ALERT_THRESHOLDS permission (enforced in PL/SQL).
# ============================================================

@app.post("/api/admin/alert-config")
def create_alert_config():
    if not _is_authenticated():
        return _login_required_api()

    data = request.get_json(silent=True) or {}
    config_name      = data.get("config_name", "").strip()
    alert_source     = data.get("alert_source", "").strip().upper()
    threshold_percent = data.get("threshold_percent")
    effective_from   = data.get("effective_from", "").strip() or None
    effective_to     = data.get("effective_to", "").strip() or None

    if not config_name:
        return jsonify({"success": False, "error": "config_name is required."}), 400
    if alert_source not in ("OBSERVATION", "PREDICTION", "BOTH"):
        return jsonify({"success": False, "error": "alert_source must be OBSERVATION, PREDICTION or BOTH."}), 400
    try:
        threshold_percent = float(threshold_percent)
        if threshold_percent < 0:
            raise ValueError()
    except (TypeError, ValueError):
        return jsonify({"success": False, "error": "threshold_percent must be a non-negative number."}), 400

    user_id = session.get("user_id")

    try:
        import oracledb
        from backend.auth_service import _get_auth_connection

        with _get_auth_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)

                eff_from_date = None
                eff_to_date   = None

                if effective_from:
                    import datetime
                    eff_from_date = datetime.datetime.strptime(
                        effective_from, "%Y-%m-%d"
                    ).date()
                if effective_to:
                    import datetime
                    eff_to_date = datetime.datetime.strptime(
                        effective_to, "%Y-%m-%d"
                    ).date()

                cur.callproc(
                    "commodity_project.price_alert_config_pkg.create_config",
                    [
                        user_id,
                        config_name,
                        alert_source,
                        threshold_percent,
                        out_id,
                        eff_from_date,
                        eff_to_date,
                    ]
                )
                conn.commit()
                new_id = int(out_id.getvalue())

        return jsonify({
            "success": True,
            "alert_config_id": new_id,
            "message": f"Alert configuration '{config_name}' created successfully.",
        })

    except Exception as exc:
        app.logger.exception("Alert config creation failed")
        msg = str(exc)
        # Surface Oracle application errors to the client.
        if hasattr(exc, "args") and exc.args:
            err_obj = exc.args[0]
            if hasattr(err_obj, "message"):
                msg = err_obj.message
        return jsonify({"success": False, "error": msg}), 400


# ============================================================
# AI QUESTION-ANSWERING API  (protected)
# ============================================================

@app.post("/api/assistant/ask")
def assistant_ask():
    if not _is_authenticated():
        return _login_required_api()

    data = request.get_json(silent=True) or {}
    question = data.get("question")

    if not isinstance(question, str) or not question.strip():
        return jsonify({
            "success": False,
            "error": "Please enter a question.",
        }), 400

    try:
        result = answer_question(question)
        return jsonify(result)

    except ValueError as error:
        return jsonify({"success": False, "error": str(error)}), 400

    except Exception:
        app.logger.exception("Assistant request failed")

        return jsonify({
            "success": False,
            "error": "The assistant could not process this question.",
        }), 500


# ============================================================
# SESSION INFO API  (used by frontend to get user display name)
# ============================================================

@app.get("/api/session")
def session_info():
    if not _is_authenticated():
        return jsonify({"authenticated": False}), 401

    return jsonify({
        "authenticated": True,
        "username": session.get("username"),
        "full_name": session.get("full_name"),
    })


# ============================================================
# PROTECTED HTML PAGES
# ============================================================

@app.get("/")
def home():
    if not _is_authenticated():
        return _login_required_page()

    index_file = FRONTEND_DIR / "index.html"

    if not index_file.exists():
        return jsonify({
            "message": "Flask API is running.",
            "frontend": "Not created yet.",
        })

    return send_from_directory(FRONTEND_DIR, "index.html")


@app.get("/market")
def market_page():
    if not _is_authenticated():
        return _login_required_page()

    market_file = FRONTEND_DIR / "market.html"

    if not market_file.exists():
        return jsonify({"error": "Market details page not found."}), 404

    return send_from_directory(FRONTEND_DIR, "market.html")


# ============================================================
# FRONTEND ASSETS
# Protect HTML pages; allow CSS/JS/images publicly.
# ============================================================

_PROTECTED_HTML = {"assistant.html"}


@app.get("/assets/<path:filename>")
def frontend_assets(filename):
    if filename in _PROTECTED_HTML and not _is_authenticated():
        return _login_required_page()

    return send_from_directory(FRONTEND_DIR, filename)


# ============================================================
# ERROR HANDLERS
# ============================================================

@app.errorhandler(404)
def not_found(error):
    if request.path.startswith("/api/"):
        return jsonify({
            "success": False,
            "error": "API endpoint not found.",
        }), 404

    return jsonify({"success": False, "error": "Page not found."}), 404


# ============================================================
# APPLICATION START
# ============================================================

if __name__ == "__main__":

    print("\n" + "=" * 65)
    print("GLOBAL COMMODITY PRICE PREDICTION SYSTEM")
    print("FLASK BACKEND STARTING")
    print("=" * 65)

    print("\nAvailable endpoints:")
    print("http://127.0.0.1:5000/login")
    print("http://127.0.0.1:5000/api/health")
    print("http://127.0.0.1:5000/api/dashboard")
    print("http://127.0.0.1:5000/api/markets")
    print("http://127.0.0.1:5000/api/oracle/status")
    print("http://127.0.0.1:5000/api/oracle/history")
    print("http://127.0.0.1:5000/api/assistant/ask")

    app.run(
        host="127.0.0.1",
        port=5000,
        debug=True,
    )
