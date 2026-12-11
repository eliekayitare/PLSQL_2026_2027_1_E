import csv
import logging
from io import StringIO

import oracledb
from django.conf import settings
from django.contrib import messages
from django.http import HttpResponse, HttpResponseForbidden, HttpResponseNotFound
from django.shortcuts import redirect, render
from django.views.decorators.http import require_POST

from . import assistant, auth, db, services
from .decorators import application_login_required
from .forms import ChatForm, HarvestForm, LoanApplicationForm, LoginForm

logger = logging.getLogger(__name__)
SUPPORTED_ROLES = {"FARMER", "MARKET_OFFICER", "SYSTEM_ADMIN"}


def home(request):
    return render(
        request,
        "portal/spa.html",
        {
            "debug": settings.DEBUG,
            "frontend_dev_server": settings.FRONTEND_DEV_SERVER_URL,
        },
    )


def login_view(request):
    if request.session.get("app_token"):
        return redirect("dashboard")
    form = LoginForm(request.POST if request.method == "POST" else None)
    if request.method == "POST" and form.is_valid():
        try:
            token = auth.authenticate_and_create_session(
                form.cleaned_data["username"].strip(),
                form.cleaned_data["password"],
            )
        except db.OracleConfigurationError:
            logger.exception("AgriFin Oracle settings are unavailable during login.")
            return render(request, "portal/service_unavailable.html", status=503)
        except oracledb.DatabaseError:
            logger.exception("Oracle login operation failed.")
            return render(request, "portal/service_unavailable.html", status=503)

        if token is None:
            form.add_error(None, "The username or password is incorrect.")
        else:
            request.session.flush()
            request.session["app_token"] = token
            request.session.set_expiry(settings.SESSION_COOKIE_AGE)
            return redirect("dashboard")
    return render(request, "portal/login.html", {"form": form})


@require_POST
def logout_view(request):
    token = request.session.get("app_token")
    request.session.flush()
    if token:
        try:
            auth.revoke_session(token)
        except (db.OracleConfigurationError, oracledb.DatabaseError):
            logger.exception("Could not revoke the Oracle application session.")
            messages.error(
                request,
                "You have been signed out of this browser, but the server could not "
                "confirm session revocation. Contact support if this persists.",
            )
            return redirect("login")
    messages.success(request, "You have been signed out.")
    return redirect("login")


@application_login_required
def dashboard(request):
    roles = request.principal["roles"]
    if "SYSTEM_ADMIN" in roles:
        return redirect("admin_dashboard")
    if "MARKET_OFFICER" in roles:
        return redirect("officer_dashboard")
    if "FARMER" not in roles or request.principal["farmer_id"] is None:
        return HttpResponseForbidden("No supported AgriFin portal role is assigned.")
    return _render_farmer_dashboard(request)


@application_login_required
def farmer_dashboard(request):
    principal = request.principal
    if "FARMER" not in principal["roles"] or principal["farmer_id"] is None:
        return HttpResponseForbidden("A linked FARMER role is required.")
    return _render_farmer_dashboard(request)


def _render_farmer_dashboard(request):
    principal = request.principal
    summary = services.fetch_dashboard(
        request.oracle_connection,
        principal["farmer_id"],
    )
    return render(
        request,
        "portal/farmer_dashboard.html",
        {"summary": summary},
    )


@application_login_required
def loan_application(request):
    principal = request.principal
    if "FARMER" not in principal["roles"] or principal["farmer_id"] is None:
        return HttpResponseForbidden("A linked FARMER role is required.")

    commodities, _seasons = services.fetch_harvest_form_options(
        request.oracle_connection, principal.get("district_id")
    )
    credit_profile = services.fetch_credit_profile(
        request.oracle_connection, principal["farmer_id"]
    )
    form = LoanApplicationForm(
        request.POST if request.method == "POST" else None,
        commodities=commodities,
    )
    if request.method == "POST" and form.is_valid():
        try:
            loan_id, interest_rate = services.apply_for_loan(
                request.oracle_connection,
                principal,
                form.cleaned_data,
            )
        except oracledb.DatabaseError as error:
            message = services.business_rule_message(error)
            if message:
                messages.error(request, message)
            else:
                logger.exception("Loan application procedure failed.")
                messages.error(
                    request,
                    "The loan request could not be completed. Please try again later.",
                )
        else:
            messages.success(
                request,
                f"Loan application {loan_id} was submitted at a "
                f"{interest_rate}% repayment-history rate.",
            )
            return redirect("dashboard")

    return render(
        request,
        "portal/loan_application.html",
        {"form": form, "credit_profile": credit_profile},
    )


@application_login_required
def harvest_create(request):
    principal = request.principal
    if "FARMER" not in principal["roles"] or principal["farmer_id"] is None:
        return HttpResponseForbidden("A linked FARMER role is required.")
    if principal["district_id"] is None:
        return render(
            request,
            "portal/harvest_unavailable.html",
            {"reason": "Your farmer account does not have a district assigned."},
            status=409,
        )

    connection = request.oracle_connection
    commodities, seasons = services.fetch_harvest_form_options(
        connection, principal.get("district_id")
    )
    form = HarvestForm(
        request.POST if request.method == "POST" else None,
        commodities=commodities,
        seasons=seasons,
    )
    benchmark_preview = None

    if request.method == "POST" and form.is_valid():
        try:
            harvest_id, benchmark_preview = services.create_harvest(
                connection,
                principal,
                form.cleaned_data,
            )
        except LookupError as error:
            form.add_error(None, str(error))
        except oracledb.DatabaseError as error:
            message = services.business_rule_message(error)
            if message:
                form.add_error(None, message)
            else:
                logger.exception("Harvest creation procedure failed.")
                form.add_error(
                    None,
                    "The harvest could not be submitted. Please try again later.",
                )
        else:
            messages.success(request, f"Harvest record {harvest_id} was submitted.")
            return redirect("dashboard")

    if form["commodity_id"].value():
        try:
            benchmark_preview = services.fetch_harvest_benchmark(
                connection,
                principal["district_id"],
                int(form["commodity_id"].value()),
            )
        except (TypeError, ValueError):
            benchmark_preview = None

    return render(
        request,
        "portal/harvest_form.html",
        {
            "form": form,
            "benchmark_preview": benchmark_preview,
            "commodities_available": bool(commodities),
            "seasons_available": bool(seasons),
        },
    )


@application_login_required
def market_prices(request):
    principal = request.principal
    roles = set(principal["roles"])
    if not roles.intersection(SUPPORTED_ROLES):
        return HttpResponseForbidden("A supported AgriFin role is required.")
    is_staff = bool(roles.intersection({"MARKET_OFFICER", "SYSTEM_ADMIN"}))
    district_id = None if is_staff else principal["district_id"]
    prices = services.fetch_market_prices(
        request.oracle_connection,
        district_id,
    )
    return render(
        request,
        "portal/market_prices.html",
        {
            "prices": prices,
            "scope_label": (
                "all districts" if is_staff else
                principal.get("district_name") or "all districts"
            ),
        },
    )


@application_login_required
def forecasts(request):
    if not set(request.principal["roles"]).intersection(SUPPORTED_ROLES):
        return HttpResponseForbidden("A supported AgriFin role is required.")
    try:
        predictions = services.fetch_forecasts(request.oracle_connection)
    except oracledb.DatabaseError:
        logger.exception("Maize forecast view is unavailable.")
        return render(request, "portal/service_unavailable.html", status=503)
    model_metrics = {}
    forecast_series = {}
    forecast_months = []
    for prediction in predictions:
        model_name = prediction["model_name"]
        if model_name not in model_metrics:
            model_metrics[model_name] = {
                "holdout_mae_rwf": prediction["holdout_mae_rwf"],
                "holdout_rmse_rwf": prediction["holdout_rmse_rwf"],
                "holdout_mape_pct": prediction["holdout_mape_pct"],
                "holdout_observations": prediction["holdout_observations"],
                "training_end_month": prediction["training_end_month"],
            }
            forecast_series[model_name] = []
        month_label = prediction["forecast_month"].strftime("%b %Y")
        if month_label not in forecast_months:
            forecast_months.append(month_label)
        forecast_series[model_name].append(
            float(prediction["predicted_price_rwf"])
        )
    chart_data = {
        "labels": forecast_months,
        "series": forecast_series,
    }
    return render(
        request,
        "portal/forecasts.html",
        {
            "predictions": predictions,
            "model_metrics": model_metrics.items(),
            "chart_data": chart_data,
        },
    )


@application_login_required
def analytics(request):
    if not set(request.principal["roles"]).intersection(SUPPORTED_ROLES):
        return HttpResponseForbidden("A supported AgriFin role is required.")
    results = services.fetch_analytics(request.oracle_connection)
    chart_data = {
        "monthly_labels": [
            item["month_label"] for item in results["monthly_prices"]
        ],
        "monthly_medians": [
            float(item["median_price_rwf"])
            for item in results["monthly_prices"]
        ],
        "province_labels": [
            item["province_name"] for item in results["province_prices"]
        ],
        "province_medians": [
            float(item["median_price_rwf"])
            for item in results["province_prices"]
        ],
    }
    return render(
        request,
        "portal/analytics.html",
        {"analytics": results, "chart_data": chart_data},
    )


@application_login_required
def officer_dashboard(request):
    if "MARKET_OFFICER" not in request.principal["roles"]:
        return HttpResponseForbidden("A MARKET_OFFICER role is required.")
    overview = services.fetch_officer_dashboard(request.oracle_connection)
    return render(
        request,
        "portal/staff_dashboard.html",
        {"role_title": "Market Officer", "overview": overview},
    )


@application_login_required
def admin_dashboard(request):
    if "SYSTEM_ADMIN" not in request.principal["roles"]:
        return HttpResponseForbidden("A SYSTEM_ADMIN role is required.")
    overview = services.fetch_admin_overview(request.oracle_connection)
    return render(
        request,
        "portal/staff_dashboard.html",
        {"role_title": "System Admin", "overview": overview},
    )


@application_login_required
def reports(request):
    roles = set(request.principal["roles"])
    if not roles.intersection(SUPPORTED_ROLES):
        return HttpResponseForbidden("A supported AgriFin role is required.")
    return render(
        request,
        "portal/reports.html",
        {
            "is_staff": bool(
                roles.intersection({"MARKET_OFFICER", "SYSTEM_ADMIN"})
            )
        },
    )


@application_login_required
def download_report(request, report_name):
    roles = set(request.principal["roles"])
    is_staff = bool(roles.intersection({"MARKET_OFFICER", "SYSTEM_ADMIN"}))
    if is_staff:
        farmer_id = None
    elif "FARMER" in roles and request.principal.get("farmer_id") is not None:
        farmer_id = request.principal["farmer_id"]
    else:
        return HttpResponseForbidden("A supported AgriFin role is required.")

    try:
        description, rows = services.fetch_report(
            request.oracle_connection,
            report_name,
            farmer_id=farmer_id,
        )
    except ValueError:
        return HttpResponseNotFound("That report is not available.")

    output = StringIO(newline="")
    writer = csv.writer(output)
    writer.writerow(column[0] for column in description)
    for row in rows:
        writer.writerow(_safe_csv_value(value) for value in row)

    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = (
        f'attachment; filename="agrifin_{report_name}_report.csv"'
    )
    response["Cache-Control"] = "private, no-store"
    response["X-Content-Type-Options"] = "nosniff"
    return response


@application_login_required
def assistant_chat(request):
    roles = set(request.principal["roles"])
    if not roles.intersection(SUPPORTED_ROLES):
        return HttpResponseForbidden("A supported AgriFin role is required.")

    form = ChatForm(request.POST if request.method == "POST" else None)
    answer_text = None
    if request.method == "POST" and form.is_valid():
        try:
            answer_text = assistant.answer(
                form.cleaned_data["question"],
                request.principal,
                request.oracle_connection,
            )
        except (
            assistant.AssistantUnavailable,
            ImportError,
            OSError,
            RuntimeError,
            ValueError,
            oracledb.DatabaseError,
        ):
            logger.exception("AgriFin local assistant request failed.")
            messages.error(
                request,
                "The assistant could not access its configured Oracle data or "
                "local model. Check the AI_ORACLE_* settings and Ollama; see "
                "the Django server log for details.",
            )
    return render(
        request,
        "portal/assistant.html",
        {"form": form, "answer_text": answer_text},
    )


def _safe_csv_value(value):
    if isinstance(value, str):
        significant_text = value.lstrip(" \t\r\n")
        if significant_text.startswith(("=", "+", "-", "@")):
            return "'" + value
    return value
