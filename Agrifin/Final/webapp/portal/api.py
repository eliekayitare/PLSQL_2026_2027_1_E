import csv
import json
import logging
from functools import wraps
from io import StringIO

import oracledb
from django import forms as django_forms
from django.conf import settings
from django.contrib.auth.hashers import make_password
from django.http import HttpResponse, JsonResponse
from django.middleware.csrf import get_token
from django.utils import timezone
from django.views.decorators.http import require_http_methods

from . import assistant, auth, db, services
from .forms import (
    AdminPasswordResetForm,
    AdminUserCreateForm,
    ChatForm,
    FarmerAccountCreateForm,
    CreditRiskPolicyForm,
    HarvestSaleForm,
    HarvestSeasonForm,
    HarvestSeasonRenameForm,
    HarvestForm,
    HarvestReviewForm,
    LoanApplicationForm,
    LoginForm,
    CommodityPricePolicyForm,
    OfficerLoanReviewForm,
    RepaymentForm,
)

logger = logging.getLogger(__name__)
SUPPORTED_ROLES = {"FARMER", "MARKET_OFFICER", "SYSTEM_ADMIN"}


def api_application_login_required(view):
    @wraps(view)
    def wrapped(request, *args, **kwargs):
        token = request.session.get("app_token")
        if not token:
            return JsonResponse({"error": "Sign in to continue."}, status=401)
        try:
            with db.authenticated_connection(token) as connection:
                principal = auth.load_current_principal(connection)
                if principal is None:
                    request.session.flush()
                    return JsonResponse(
                        {"error": "Your session has ended. Sign in again."}, status=401
                    )
                request.principal = principal
                request.oracle_connection = connection
                return view(request, *args, **kwargs)
        except db.OracleConfigurationError:
            logger.exception("AgriFin Oracle settings are unavailable.")
            return JsonResponse({"error": "The database is unavailable."}, status=503)
        except oracledb.DatabaseError as error:
            if db.oracle_error_code(error) == 20009:
                request.session.flush()
                return JsonResponse(
                    {"error": "Your session has expired. Sign in again."}, status=401
                )
            logger.exception("Oracle API request failed.")
            return JsonResponse({"error": "The database request failed."}, status=503)

    return wrapped


def api_role_required(*required_roles):
    def decorate(view):
        @wraps(view)
        def wrapped(request, *args, **kwargs):
            if not set(request.principal["roles"]).intersection(required_roles):
                return JsonResponse(
                    {"error": "Your application role cannot perform this action."},
                    status=403,
                )
            return view(request, *args, **kwargs)

        return wrapped

    return decorate


@require_http_methods(["GET"])
def session(request):
    principal = None
    token = request.session.get("app_token")
    if token:
        try:
            with db.authenticated_connection(token) as connection:
                principal = auth.load_current_principal(connection)
        except db.OracleConfigurationError:
            logger.exception("AgriFin Oracle settings are unavailable.")
            return JsonResponse({"error": "The database is unavailable."}, status=503)
        except oracledb.DatabaseError as error:
            if db.oracle_error_code(error) != 20009:
                logger.exception("Could not verify the AgriFin application session.")
                return JsonResponse(
                    {"error": "The database is unavailable."}, status=503
                )
            request.session.flush()
        if principal is None:
            request.session.flush()

    return JsonResponse(
        {
            "authenticated": principal is not None,
            "principal": principal,
            "csrfToken": get_token(request),
        }
    )


@require_http_methods(["POST"])
def login(request):
    payload, error = _read_payload(request)
    if error:
        return error
    form = LoginForm(payload)
    if not form.is_valid():
        return _form_error(form)

    try:
        token = auth.authenticate_and_create_session(
            form.cleaned_data["username"].strip(),
            form.cleaned_data["password"],
        )
    except db.OracleConfigurationError:
        logger.exception("AgriFin Oracle settings are unavailable during API login.")
        return JsonResponse({"error": "The database is unavailable."}, status=503)
    except oracledb.DatabaseError:
        logger.exception("Oracle login operation failed.")
        return JsonResponse({"error": "The database is unavailable."}, status=503)

    if token is None:
        return JsonResponse(
            {"error": "The username or password is incorrect."}, status=401
        )

    request.session.flush()
    request.session["app_token"] = token
    request.session.set_expiry(settings.SESSION_COOKIE_AGE)
    try:
        with db.authenticated_connection(token) as connection:
            principal = auth.load_current_principal(connection)
    except (db.OracleConfigurationError, oracledb.DatabaseError):
        logger.exception("Could not load the new AgriFin application session.")
        request.session.flush()
        return JsonResponse({"error": "The database is unavailable."}, status=503)
    if principal is None:
        request.session.flush()
        return JsonResponse({"error": "The account could not be verified."}, status=401)

    return JsonResponse(
        {"authenticated": True, "principal": principal, "csrfToken": get_token(request)}
    )


@api_application_login_required
@require_http_methods(["DELETE"])
def logout(request):
    token = request.session.get("app_token")
    try:
        auth.revoke_session(token)
    except (db.OracleConfigurationError, oracledb.DatabaseError):
        logger.exception("Could not revoke the Oracle application session.")
        request.session.flush()
        return JsonResponse(
            {"error": "You were signed out locally, but session revocation failed."},
            status=503,
        )
    request.session.flush()
    return HttpResponse(status=204)


@require_http_methods(["GET"])
@api_application_login_required
def dashboard(request):
    roles = set(request.principal["roles"])
    if "SYSTEM_ADMIN" in roles:
        result = services.fetch_admin_overview(request.oracle_connection)
    elif "MARKET_OFFICER" in roles:
        result = services.fetch_officer_dashboard(request.oracle_connection)
    elif "FARMER" in roles and request.principal.get("farmer_id") is not None:
        result = services.fetch_dashboard(
            request.oracle_connection, request.principal["farmer_id"]
        )
    else:
        return JsonResponse({"error": "No supported AgriFin role is assigned."}, status=403)
    return JsonResponse({"principal": request.principal, "dashboard": result})


@require_http_methods(["GET"])
@api_application_login_required
def analytics(request):
    commodity_raw = request.GET.get("commodity_id", "51")
    try:
        commodity_id = int(commodity_raw)
    except (TypeError, ValueError):
        return JsonResponse({"error": "Select a valid commodity."}, status=400)
    commodity_options = services.fetch_analytics_options(request.oracle_connection)
    if not any(item["commodity_id"] == commodity_id for item in commodity_options):
        return JsonResponse({"error": "Select a commodity with comparable price data."}, status=400)
    response = {
        "analytics": services.fetch_analytics(
            request.oracle_connection, commodity_id
        ),
        "forecasts": services.fetch_forecasts(request.oracle_connection),
        "commodities": commodity_options,
        "selected_commodity_id": commodity_id,
    }
    if {"MARKET_OFFICER", "SYSTEM_ADMIN"}.intersection(
        request.principal["roles"]
    ):
        response["district_loan_portfolio"] = (
            services.fetch_district_loan_portfolio(request.oracle_connection)
        )
    return JsonResponse(response)


@require_http_methods(["GET"])
@api_application_login_required
def markets(request):
    district_id = (
        request.principal.get("district_id")
        if "FARMER" in request.principal["roles"]
        else None
    )
    return JsonResponse(
        {"markets": services.fetch_market_prices(request.oracle_connection, district_id)}
    )


@require_http_methods(["GET", "POST"])
@api_application_login_required
@api_role_required("FARMER")
def farmer_harvests(request):
    principal = request.principal
    if principal.get("farmer_id") is None:
        return JsonResponse({"error": "A linked FARMER role is required."}, status=403)

    if request.method == "GET":
        commodities, seasons = services.fetch_harvest_form_options(
            request.oracle_connection, principal.get("district_id")
        )
        description, rows = services.fetch_report(
            request.oracle_connection, "harvests", farmer_id=principal["farmer_id"]
        )
        sales_description, sales_rows = services.fetch_report(
            request.oracle_connection, "sales", farmer_id=principal["farmer_id"]
        )
        return JsonResponse(
            {
                "harvests": _rows_as_dicts(description, rows),
                "sales": _rows_as_dicts(sales_description, sales_rows),
                "commodities": commodities,
                "seasons": seasons,
                "price_guides": commodities,
            }
        )

    payload, error = _read_payload(request)
    if error:
        return error
    commodities, seasons = services.fetch_harvest_form_options(
        request.oracle_connection, principal.get("district_id")
    )
    form = HarvestForm(payload, commodities=commodities, seasons=seasons)
    if not form.is_valid():
        return _form_error(form)
    try:
        harvest_id, benchmark = services.create_harvest(
            request.oracle_connection, principal, form.cleaned_data
        )
    except LookupError as error:
        return JsonResponse({"error": str(error)}, status=400)
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The harvest could not be submitted.")
    return JsonResponse(
        {
            "harvest_id": harvest_id,
            "benchmark": benchmark,
            "verification_status": "PENDING",
        },
        status=201,
    )


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("FARMER")
def record_harvest_sale(request):
    payload, error = _read_payload(request)
    if error:
        return error
    form = HarvestSaleForm(payload)
    if not form.is_valid():
        return _form_error(form)
    try:
        sale_id = services.record_harvest_sale(
            request.oracle_connection, form.cleaned_data
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The harvest sale could not be recorded.")
    return JsonResponse({"sale_id": sale_id}, status=201)


@require_http_methods(["GET", "POST"])
@api_application_login_required
@api_role_required("FARMER")
def farmer_loans(request):
    principal = request.principal
    if principal.get("farmer_id") is None:
        return JsonResponse({"error": "A linked FARMER role is required."}, status=403)

    if request.method == "GET":
        description, rows = services.fetch_report(
            request.oracle_connection, "loans", farmer_id=principal["farmer_id"]
        )
        return JsonResponse({"loans": _rows_as_dicts(description, rows)})

    payload, error = _read_payload(request)
    if error:
        return error
    commodities, _seasons = services.fetch_harvest_form_options(
        request.oracle_connection, principal.get("district_id")
    )
    form = LoanApplicationForm(payload, commodities=commodities)
    if not form.is_valid():
        return _form_error(form)
    try:
        loan_id, interest_rate = services.apply_for_loan(
            request.oracle_connection, principal, form.cleaned_data
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The loan request could not be completed.")
    return JsonResponse(
        {
            "loan_id": loan_id,
            "interest_rate": interest_rate,
            "status": "PENDING",
        },
        status=201,
    )


@require_http_methods(["GET"])
@api_application_login_required
@api_role_required("MARKET_OFFICER")
def officer_queue(request):
    return JsonResponse(
        {"queue": services.fetch_officer_dashboard(request.oracle_connection)}
    )


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("MARKET_OFFICER")
def review_loan(request, loan_id):
    payload, error = _read_payload(request)
    if error:
        return error
    form = OfficerLoanReviewForm(payload)
    if not form.is_valid():
        return _form_error(form)
    try:
        services.review_loan(
            request.oracle_connection,
            loan_id,
            form.cleaned_data["decision"],
            form.cleaned_data["notes"],
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The loan decision could not be saved.")
    return JsonResponse({"loan_id": loan_id, "status": form.cleaned_data["decision"]})


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def disburse_loan(request, loan_id):
    try:
        services.disburse_loan(request.oracle_connection, loan_id)
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The loan could not be disbursed.")
    return JsonResponse({"loan_id": loan_id, "status": "DISBURSED"})


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("MARKET_OFFICER")
def verify_harvest(request, harvest_id):
    payload, error = _read_payload(request)
    if error:
        return error
    form = HarvestReviewForm(payload)
    if not form.is_valid():
        return _form_error(form)
    try:
        services.verify_harvest(
            request.oracle_connection,
            harvest_id,
            form.cleaned_data["decision"],
            form.cleaned_data["notes"],
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The harvest review could not be saved.")
    return JsonResponse(
        {"harvest_id": harvest_id, "status": form.cleaned_data["decision"]}
    )


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("MARKET_OFFICER", "SYSTEM_ADMIN")
def record_repayment(request):
    payload, error = _read_payload(request)
    if error:
        return error
    form = RepaymentForm(payload)
    if not form.is_valid():
        return _form_error(form)
    if form.cleaned_data["payment_date"] > timezone.localdate():
        return JsonResponse({"errors": {"payment_date": ["Date cannot be in the future."]}}, status=400)
    try:
        repayment_id = services.record_repayment(
            request.oracle_connection,
            form.cleaned_data["loan_id"],
            form.cleaned_data["amount_paid"],
            form.cleaned_data["payment_date"],
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The payment could not be recorded.")
    return JsonResponse({"repayment_id": repayment_id}, status=201)


@require_http_methods(["GET"])
@api_application_login_required
@api_role_required("MARKET_OFFICER", "SYSTEM_ADMIN")
def repayment_options(request):
    return JsonResponse(
        {"disbursed_loans": services.fetch_disbursed_loans(request.oracle_connection)}
    )


@require_http_methods(["GET"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def approved_loans(request):
    return JsonResponse(
        {"approved_loans": services.fetch_approved_loans(request.oracle_connection)}
    )


@require_http_methods(["GET", "POST"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def admin_users(request):
    if request.method == "GET":
        return JsonResponse(
            {
                "users": services.fetch_admin_users(request.oracle_connection),
                "options": services.fetch_admin_options(request.oracle_connection),
            }
        )

    payload, error = _read_payload(request)
    if error:
        return error
    form = AdminUserCreateForm(payload)
    if not form.is_valid():
        return _form_error(form)
    password_hash = make_password(form.cleaned_data["password"])
    try:
        app_user_id = services.create_app_user(
            request.oracle_connection,
            form.cleaned_data["username"],
            password_hash,
            form.cleaned_data["farmer_id"],
            form.cleaned_data["role_name"],
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The application account could not be created.")
    return JsonResponse({"app_user_id": app_user_id}, status=201)


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def admin_create_farmer(request):
    payload, error = _read_payload(request)
    if error:
        return error
    form = FarmerAccountCreateForm(payload)
    if not form.is_valid():
        return _form_error(form)
    password_hash = make_password(form.cleaned_data["password"])
    try:
        farmer_id, app_user_id = services.create_farmer_account(
            request.oracle_connection,
            form.cleaned_data["name"],
            form.cleaned_data["district_id"],
            form.cleaned_data["username"],
            password_hash,
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The farmer account could not be created.")
    return JsonResponse(
        {"farmer_id": farmer_id, "app_user_id": app_user_id}, status=201
    )


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def admin_create_season(request):
    payload, error = _read_payload(request)
    if error:
        return error
    form = HarvestSeasonForm(payload)
    if not form.is_valid():
        return _form_error(form)
    try:
        services.create_harvest_season(
            request.oracle_connection,
            form.cleaned_data["season_code"],
            form.cleaned_data["start_date"],
            form.cleaned_data["end_date"],
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The harvest season could not be created.")
    return JsonResponse({"season_code": form.cleaned_data["season_code"]}, status=201)


@require_http_methods(["PATCH"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def admin_rename_season(request, season_code):
    payload, error = _read_payload(request)
    if error:
        return error
    form = HarvestSeasonRenameForm(payload)
    if not form.is_valid():
        return _form_error(form)
    new_season_code = form.cleaned_data["season_code"]
    try:
        services.rename_harvest_season(
            request.oracle_connection,
            season_code,
            new_season_code,
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The harvest season could not be renamed.")
    return JsonResponse(
        {"old_season_code": season_code, "season_code": new_season_code}
    )


@require_http_methods(["POST"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def admin_set_price_policy(request):
    payload, error = _read_payload(request)
    if error:
        return error
    form = CommodityPricePolicyForm(
        payload,
        commodities=services.fetch_harvest_form_options(request.oracle_connection)[0],
    )
    if not form.is_valid():
        return _form_error(form)
    try:
        services.set_commodity_price_policy(
            request.oracle_connection,
            int(form.cleaned_data["commodity_id"]),
            form.cleaned_data["minimum_price_rwf"],
            form.cleaned_data["agreed_price_rwf"],
            form.cleaned_data["maximum_price_rwf"],
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The commodity price guide could not be saved.")
    return JsonResponse(
        {"commodity_id": int(form.cleaned_data["commodity_id"])},
        status=200,
    )


@require_http_methods(["PATCH"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def admin_set_credit_risk_policy(request):
    payload, error = _read_payload(request)
    if error:
        return error
    form = CreditRiskPolicyForm(payload)
    if not form.is_valid():
        return _form_error(form)
    try:
        services.set_credit_risk_policy(
            request.oracle_connection,
            form.cleaned_data,
        )
    except oracledb.DatabaseError as error:
        return _oracle_error(error, "The credit-risk policy could not be saved.")
    return JsonResponse({"status": "saved"})


@require_http_methods(["PATCH"])
@api_application_login_required
@api_role_required("SYSTEM_ADMIN")
def admin_update_user(request, app_user_id):
    payload, error = _read_payload(request)
    if error:
        return error

    if set(payload) == {"password"}:
        form = AdminPasswordResetForm(payload)
        if not form.is_valid():
            return _form_error(form)
        password_hash = make_password(form.cleaned_data["password"])
        try:
            services.reset_user_password(
                request.oracle_connection, app_user_id, password_hash
            )
        except oracledb.DatabaseError as error:
            return _oracle_error(error, "The password could not be reset.")
        return JsonResponse({"app_user_id": app_user_id, "password": "RESET"})

    if (
        set(payload) == {"status"}
        and isinstance(payload["status"], str)
        and payload["status"] in {"ACTIVE", "INACTIVE"}
    ):
        try:
            services.set_user_status(
                request.oracle_connection, app_user_id, payload["status"]
            )
        except oracledb.DatabaseError as error:
            return _oracle_error(error, "The account status could not be updated.")
        return JsonResponse({"app_user_id": app_user_id, "status": payload["status"]})

    if (
        set(payload) == {"role_name", "is_active"}
        and isinstance(payload["role_name"], str)
        and isinstance(payload["is_active"], str)
        and payload["role_name"] in SUPPORTED_ROLES
        and payload["is_active"] in {"Y", "N"}
    ):
        try:
            services.set_user_role(
                request.oracle_connection,
                app_user_id,
                payload["role_name"],
                payload["is_active"],
            )
        except oracledb.DatabaseError as error:
            return _oracle_error(error, "The user role could not be updated.")
        return JsonResponse(
            {
                "app_user_id": app_user_id,
                "role_name": payload["role_name"],
                "is_active": payload["is_active"],
            }
        )

    return JsonResponse(
        {
            "error": (
                "Provide either a supported account status or one role name "
                "and its Y/N active state."
            )
        },
        status=400,
    )


@require_http_methods(["POST"])
@api_application_login_required
def assistant_chat(request):
    if not set(request.principal["roles"]).intersection(SUPPORTED_ROLES):
        return JsonResponse({"error": "A supported AgriFin role is required."}, status=403)
    payload, error = _read_payload(request)
    if error:
        return error
    form = ChatForm(payload)
    if not form.is_valid():
        return _form_error(form)
    try:
        answer = assistant.answer(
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
        logger.exception("AgriFin assistant API request failed.")
        return JsonResponse(
            {
                "error": (
                    "The assistant could not access the configured Oracle data "
                    "or local model. Check AI_ORACLE_* settings and Ollama; "
                    "see the Django server log for details."
                )
            },
            status=503,
        )
    return JsonResponse({"answer": answer})


@require_http_methods(["GET"])
@api_application_login_required
def report_download(request, report_name):
    roles = set(request.principal["roles"])
    if roles.intersection({"MARKET_OFFICER", "SYSTEM_ADMIN"}):
        farmer_id = None
    elif "FARMER" in roles and request.principal.get("farmer_id") is not None:
        farmer_id = request.principal["farmer_id"]
    else:
        return JsonResponse({"error": "A supported AgriFin role is required."}, status=403)

    try:
        description, rows = services.fetch_report(
            request.oracle_connection, report_name, farmer_id=farmer_id
        )
    except ValueError:
        return JsonResponse({"error": "That report is not available."}, status=404)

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


def _read_payload(request):
    try:
        payload = json.loads(request.body or b"{}")
    except (UnicodeDecodeError, json.JSONDecodeError):
        return None, JsonResponse({"error": "Send a valid JSON object."}, status=400)
    if not isinstance(payload, dict):
        return None, JsonResponse({"error": "Send a valid JSON object."}, status=400)
    return payload, None


def _form_error(form):
    return JsonResponse({"errors": form.errors.get_json_data()}, status=400)


def _oracle_error(error, fallback):
    code = db.oracle_error_code(error)
    if code == 20009:
        return JsonResponse(
            {"error": "That action is no longer available for the current record state."},
            status=409,
        )
    message = services.business_rule_message(error)
    if message:
        return JsonResponse({"error": message}, status=400)
    logger.exception("AgriFin database operation failed.")
    return JsonResponse({"error": fallback}, status=503)


def _rows_as_dicts(description, rows):
    columns = [column[0].lower() for column in description]
    return [dict(zip(columns, row)) for row in rows]


def _safe_csv_value(value):
    if isinstance(value, str):
        significant_text = value.lstrip(" \t\r\n")
        if significant_text.startswith(("=", "+", "-", "@")):
            return "'" + value
    return value
