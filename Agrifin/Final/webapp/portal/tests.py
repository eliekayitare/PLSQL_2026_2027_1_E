from contextlib import nullcontext
from datetime import date, datetime
from decimal import Decimal
import hashlib
import json
from unittest.mock import call, patch

import oracledb
from django.conf import settings
from django.core.management import CommandError, call_command
from django.test import Client, SimpleTestCase, override_settings
from django.urls import reverse

from . import assistant, auth, db, services
from .forms import (
    ChatForm,
    CreditRiskPolicyForm,
    HarvestForm,
    HarvestSeasonRenameForm,
    LoanApplicationForm,
)


class HarvestSeasonRenameFormTests(SimpleTestCase):
    def test_accepts_professional_season_code(self):
        form = HarvestSeasonRenameForm({"season_code": "2026-27-SEASON-A"})
        self.assertTrue(form.is_valid(), form.errors)

    def test_rejects_spaces_and_overlong_codes(self):
        form = HarvestSeasonRenameForm({"season_code": "2026 season " + "x" * 20})
        self.assertFalse(form.is_valid())
        self.assertIn("season_code", form.errors)


class LoanApplicationFormTests(SimpleTestCase):
    def test_accepts_a_supported_repayment_term(self):
        form = LoanApplicationForm(
            {
                "amount": "1000.00",
                "purpose": "Buy bean seeds for the next season",
                "target_commodity_id": "1",
                "repayment_term_months": "12",
            }
        )
        self.assertTrue(form.is_valid(), form.errors)

    def test_rejects_unsupported_repayment_term(self):
        form = LoanApplicationForm(
            {
                "amount": "1000.00",
                "purpose": "Buy bean seeds for the next season",
                "target_commodity_id": "1",
                "repayment_term_months": "48",
            }
        )
        self.assertFalse(form.is_valid())
        self.assertIn("repayment_term_months", form.errors)

    def test_rejects_non_positive_amount(self):
        form = LoanApplicationForm(
            {
                "amount": "0",
                "purpose": "Buy bean seeds for the next season",
                "target_commodity_id": "1",
                "repayment_term_months": "12",
            }
        )
        self.assertFalse(form.is_valid())
        self.assertIn("amount", form.errors)


class CreditRiskPolicyFormTests(SimpleTestCase):
    def test_accepts_rates_below_the_project_cap(self):
        form = CreditRiskPolicyForm(
            {
                "base_interest_rate_pct": "8",
                "late_payment_premium_pct": "0.5",
                "default_premium_pct": "2",
                "maximum_interest_rate_pct": "15",
                "grace_period_days": "30",
            }
        )
        self.assertTrue(form.is_valid(), form.errors)

    def test_rejects_base_rate_above_configured_cap(self):
        form = CreditRiskPolicyForm(
            {
                "base_interest_rate_pct": "12",
                "late_payment_premium_pct": "0.5",
                "default_premium_pct": "2",
                "maximum_interest_rate_pct": "10",
                "grace_period_days": "30",
            }
        )
        self.assertFalse(form.is_valid())
        self.assertIn("base_interest_rate_pct", form.errors)


class HarvestFormTests(SimpleTestCase):
    def test_rejects_commodity_not_in_server_supplied_choices(self):
        form = HarvestForm(
            {
                "commodity_id": "999",
                "season_code": "2026A",
                "harvest_date": "2026-12-01",
                "quantity_kg": "25",
                "listing_price": "100",
            },
            commodities=[{"commodity_id": 1, "commodity_name": "Maize"}],
            seasons=[{"season_code": "2026A"}],
        )
        self.assertFalse(form.is_valid())
        self.assertIn("commodity_id", form.errors)


class ChatFormTests(SimpleTestCase):
    def test_rejects_questions_over_the_configured_limit(self):
        form = ChatForm({"question": "x" * 1001})
        self.assertFalse(form.is_valid())
        self.assertIn("question", form.errors)


class BusinessRuleMessageTests(SimpleTestCase):
    def test_maps_database_business_rule_without_exposing_oracle_text(self):
        class OracleApplicationError(Exception):
            pass

        error = OracleApplicationError("ORA-20005: internal package message")
        self.assertEqual(
            services.business_rule_message(error),
            "The requested amount exceeds your current 50% loan cap.",
        )
        self.assertNotIn(
            "internal package message",
            services.business_rule_message(error),
        )

    def test_unknown_database_error_is_not_presented_as_a_rule_rejection(self):
        self.assertIsNone(services.business_rule_message(Exception("ORA-00942")))


class OracleSessionContextTests(SimpleTestCase):
    def test_session_identifier_is_cleared_even_when_request_fails(self):
        calls = []

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def callproc(self, procedure, parameters=None):
                calls.append((procedure, parameters))

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

            def close(self, force=False):
                calls.append(("CLOSE", force))

        class FakePool:
            def acquire(self):
                return FakeConnection()

            def drop(self, _connection):
                calls.append(("DROP", None))

        token = bytes(range(32))
        with patch("portal.db.get_pool", return_value=FakePool()):
            with self.assertRaisesRegex(RuntimeError, "view failed"):
                with db.authenticated_connection(token.hex()):
                    raise RuntimeError("view failed")

        self.assertEqual(
            calls[0],
            (
                "AGRIFIN_AUTH_PKG.SET_CURRENT_SESSION",
                [hashlib.sha256(token).digest()],
            ),
        )
        self.assertEqual(
            calls[1],
            ("AGRIFIN_AUTH_PKG.CLEAR_CURRENT_SESSION", None),
        )
        self.assertEqual(calls[2], ("CLOSE", False))

    def test_connection_is_dropped_if_session_context_cannot_be_cleared(self):
        calls = []

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def callproc(self, procedure, _parameters=None):
                calls.append(procedure)
                if procedure.endswith("CLEAR_CURRENT_SESSION"):
                    raise oracledb.DatabaseError("ORA-03113: connection lost")

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

            def close(self, force=False):
                calls.append(("CLOSE", force))

        class FakePool:
            def acquire(self):
                return FakeConnection()

            def drop(self, connection):
                calls.append(("DROP", connection))

        with patch("portal.db.get_pool", return_value=FakePool()):
            with self.assertLogs("portal.db", level="ERROR"):
                with db.authenticated_connection("01" * 32):
                    pass

        self.assertIn("AGRIFIN_AUTH_PKG.CLEAR_CURRENT_SESSION", calls)
        self.assertEqual(calls[-1][0], "DROP")

    def test_malformed_token_is_rejected_before_connection_acquisition(self):
        with patch("portal.db.get_pool") as get_pool:
            with self.assertRaises(oracledb.DatabaseError):
                with db.authenticated_connection("invalid"):
                    self.fail("Invalid token must not reach the protected request.")
        get_pool.assert_not_called()


class AuthenticationSessionRegistrationTests(SimpleTestCase):
    def test_expiry_is_bound_as_oracle_timestamp_with_time_zone(self):
        calls = []

        class FakeVariable:
            def __init__(self, data_type):
                self.data_type = data_type
                self.value = None

            def setvalue(self, _position, value):
                self.value = value

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def callfunc(self, _function, _return_type, _parameters):
                return "encoded-password"

            def var(self, data_type):
                return FakeVariable(data_type)

            def callproc(self, procedure, parameters):
                calls.append((procedure, parameters))

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

            def commit(self):
                calls.append(("COMMIT", None))

            def rollback(self):
                calls.append(("ROLLBACK", None))

        with (
            patch("portal.auth.db.oracle_connection", return_value=nullcontext(FakeConnection())),
            patch("portal.auth.check_password", return_value=True),
            patch("portal.auth.secrets.token_bytes", return_value=bytes(range(32))),
        ):
            token = auth.authenticate_and_create_session("demo", "password")

        self.assertEqual(len(token), 64)
        procedure, parameters = calls[0]
        self.assertEqual(procedure, "AGRIFIN_AUTH_PKG.REGISTER_SESSION")
        expiry_variable = parameters[2]
        self.assertEqual(expiry_variable.data_type, oracledb.DB_TYPE_TIMESTAMP_TZ)
        self.assertIsNotNone(expiry_variable.value.tzinfo)


class BusinessProcedureTests(SimpleTestCase):
    def test_credit_risk_policy_uses_governed_admin_package(self):
        calls = []

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def callproc(self, procedure, parameters):
                calls.append((procedure, parameters))

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

            def commit(self):
                calls.append(("COMMIT", None))

            def rollback(self):
                calls.append(("ROLLBACK", None))

        services.set_credit_risk_policy(
            FakeConnection(),
            {
                "base_interest_rate_pct": Decimal("8"),
                "late_payment_premium_pct": Decimal("0.5"),
                "default_premium_pct": Decimal("2"),
                "maximum_interest_rate_pct": Decimal("15"),
                "grace_period_days": 30,
            },
        )

        self.assertEqual(
            calls,
            [
                (
                    "AGRIFIN_ADMIN_PKG.SET_CREDIT_RISK_POLICY",
                    [
                        Decimal("8"),
                        Decimal("0.5"),
                        Decimal("2"),
                        Decimal("15"),
                        30,
                    ],
                ),
                ("COMMIT", None),
            ],
        )

    def test_season_rename_uses_governed_admin_package(self):
        calls = []

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def callproc(self, procedure, parameters):
                calls.append((procedure, parameters))

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

            def commit(self):
                calls.append(("COMMIT", None))

            def rollback(self):
                calls.append(("ROLLBACK", None))

        services.rename_harvest_season(
            FakeConnection(),
            "DEMO-2026-CURRENT",
            "2026-27-SEASON-A",
        )

        self.assertEqual(
            calls,
            [
                (
                    "AGRIFIN_ADMIN_PKG.RENAME_HARVEST_SEASON",
                    ["DEMO-2026-CURRENT", "2026-27-SEASON-A"],
                ),
                ("COMMIT", None),
            ],
        )

    def test_loan_submission_calls_package_with_authenticated_farmer(self):
        calls = []
        output_values = iter((321, Decimal("8.5")))

        class OutputVariable:
            def __init__(self, value):
                self.value = value

            def getvalue(self):
                return self.value

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def var(self, _data_type):
                return OutputVariable(next(output_values))

            def callproc(self, procedure, parameters):
                calls.append((procedure, parameters))

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

            def commit(self):
                calls.append(("COMMIT", None))

            def rollback(self):
                calls.append(("ROLLBACK", None))

        principal = {"farmer_id": 21}
        connection = FakeConnection()
        result = services.apply_for_loan(
            connection,
            principal,
            {
                "amount": Decimal("1000"),
                "purpose": "Buy bean seeds for the next season",
                "target_commodity_id": "3",
                "repayment_term_months": "12",
            },
        )

        self.assertEqual(result, (321, Decimal("8.5")))
        self.assertEqual(
            calls[0][0],
            "AGRIFIN_UTILS_PKG.APPLY_FOR_LOAN",
        )
        self.assertEqual(
            calls[0][1][:5],
            [
                21,
                Decimal("1000"),
                "Buy bean seeds for the next season",
                3,
                12,
            ],
        )
        self.assertEqual(calls[1], ("COMMIT", None))

    def test_credit_profile_is_returned_from_the_database_package(self):
        calls = []
        values = (675, Decimal("9.5"), 4, 1, 0)
        output_values = iter(values)

        class OutputVariable:
            def __init__(self, value):
                self.value = value

            def getvalue(self):
                return self.value

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def var(self, _data_type):
                return OutputVariable(next(output_values))

            def callproc(self, procedure, parameters):
                calls.append((procedure, parameters))

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

        result = services.fetch_credit_profile(FakeConnection(), 21)

        self.assertEqual(result["credit_score"], 675)
        self.assertEqual(result["recommended_interest_rate_pct"], Decimal("9.5"))
        self.assertEqual(calls[0][0], "AGRIFIN_UTILS_PKG.GET_CREDIT_PROFILE")

    @patch("portal.services.fetch_harvest_benchmark")
    @patch("portal.services.harvest_season_contains_date", return_value=True)
    def test_harvest_uses_server_resolved_benchmark(
        self,
        _season_contains_date,
        fetch_benchmark,
    ):
        calls = []
        benchmark = {"price_rwf": Decimal("100"), "price_date": date(2026, 12, 1)}
        fetch_benchmark.return_value = benchmark

        class OutputVariable:
            def getvalue(self):
                return 654

        class FakeCursor:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def var(self, _data_type):
                return OutputVariable()

            def callproc(self, procedure, parameters):
                calls.append((procedure, parameters))

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

            def commit(self):
                calls.append(("COMMIT", None))

            def rollback(self):
                calls.append(("ROLLBACK", None))

        principal = {"farmer_id": 21, "district_id": 8}
        connection = FakeConnection()
        data = {
            "commodity_id": "51",
            "season_code": "2026A",
            "harvest_date": date(2026, 12, 1),
            "quantity_kg": Decimal("25"),
            "listing_price": Decimal("105"),
        }
        harvest_id, selected_benchmark = services.create_harvest(
            connection,
            principal,
            data,
        )

        self.assertEqual(harvest_id, 654)
        self.assertEqual(selected_benchmark, benchmark)
        self.assertEqual(calls[0][0], "AGRIFIN_UTILS_PKG.CREATE_HARVEST")
        self.assertEqual(calls[0][1][0], 21)
        self.assertEqual(calls[0][1][6], Decimal("100"))
        fetch_benchmark.assert_called_once_with(connection, 8, 51)


class ReportQueryTests(SimpleTestCase):
    def test_farmer_report_is_filtered_by_the_authenticated_farmer_id(self):
        cursors = []

        class FakeCursor:
            description = (("HARVEST_ID",),)

            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def execute(self, query, parameters):
                self.query = query
                self.parameters = parameters

            def fetchall(self):
                return [(10,)]

        class FakeConnection:
            def cursor(self):
                cursor = FakeCursor()
                cursors.append(cursor)
                return cursor

        cursor_description, rows = services.fetch_report(
            FakeConnection(),
            "harvests",
            farmer_id=21,
        )
        self.assertEqual(cursor_description[0][0], "HARVEST_ID")
        self.assertEqual(rows, [(10,)])
        self.assertIn("h.farmer_id = :farmer_id", cursors[0].query)
        self.assertEqual(cursors[0].parameters, {"farmer_id": 21})

    def test_unknown_report_is_rejected(self):
        with self.assertRaisesMessage(ValueError, "Unsupported report type"):
            services.fetch_report(object(), "users")


class AnalyticsServiceTests(SimpleTestCase):
    def test_recent_harvest_deviation_metric_uses_the_deviation_view(self):
        statements = []

        class FakeCursor:
            description = ()

            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            def execute(self, statement, _parameters=None):
                statements.append(statement)
                if "v_recent_harvest_price_deviations" in statement:
                    self.description = (
                        ("DEVIATION_COUNT",),
                        ("LATEST_ATTEMPTED_AT",),
                    )
                    self.rows = [(2, datetime(2026, 12, 10, 12, 0))]
                else:
                    self.description = (("RESULT",),)
                    self.rows = []

            def fetchall(self):
                return self.rows

        class FakeConnection:
            def cursor(self):
                return FakeCursor()

        result = services.fetch_analytics(FakeConnection())

        self.assertEqual(result["recent_price_deviations"]["deviation_count"], 2)
        self.assertIn("v_recent_harvest_price_deviations", statements[-1])
        self.assertNotIn("food_prices", statements[-1].lower())


class AssistantScopeTests(SimpleTestCase):
    @patch("portal.assistant.services.fetch_farmer_assistant_context")
    @patch("portal.assistant.import_module")
    def test_farmer_assistant_receives_only_server_built_farmer_context(
        self,
        import_module,
        fetch_context,
    ):
        chatbot = type(
            "Chatbot",
            (),
            {"answer_farmer_question": lambda _self, question, context: "Scoped answer"},
        )()
        import_module.return_value = chatbot
        context = {"recent_loans": [{"loan_id": 8}]}
        fetch_context.return_value = context
        principal = {"roles": ("FARMER",), "farmer_id": 21}
        connection = object()

        answer = assistant.answer("How is my loan?", principal, connection)

        self.assertEqual(answer, "Scoped answer")
        fetch_context.assert_called_once_with(connection, principal)

    @patch("portal.assistant.services.fetch_farmer_assistant_context")
    @patch("portal.assistant.import_module")
    def test_staff_assistant_uses_read_only_analyst_instead_of_farmer_context(
        self,
        import_module,
        fetch_context,
    ):
        chatbot = type(
            "Chatbot",
            (),
            {"answer_question": lambda _self, question: "Portfolio answer"},
        )()
        import_module.return_value = chatbot

        answer = assistant.answer(
            "How many loans are pending?",
            {"roles": ("MARKET_OFFICER",), "farmer_id": None},
            object(),
        )

        self.assertEqual(answer, "Portfolio answer")
        fetch_context.assert_not_called()


class ProvisionAppUserCommandTests(SimpleTestCase):
    def test_farmer_role_requires_a_farmer_id(self):
        with self.assertRaisesMessage(
            CommandError,
            "A FARMER login requires --farmer-id.",
        ):
            call_command(
                "provision_app_user",
                username="demo_farmer",
                role="FARMER",
            )

    def test_non_farmer_role_rejects_farmer_id(self):
        with self.assertRaisesMessage(
            CommandError,
            "--farmer-id is only valid for a FARMER login.",
        ):
            call_command(
                "provision_app_user",
                username="demo_admin",
                role="SYSTEM_ADMIN",
                farmer_id=2,
            )


class PortalPageTests(SimpleTestCase):
    def test_login_page_renders(self):
        response = Client().get(reverse("login"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Sign in securely")
        self.assertContains(response, "csrfmiddlewaretoken")

    def test_home_renders_react_application_shell(self):
        response = Client().get(reverse("home"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'id="root"')
        self.assertContains(response, "portal-ui/app.js")

    @patch("portal.views.services.fetch_report")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_farmer_report_download_is_limited_to_the_linked_farmer(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_report,
    ):
        connection = object()
        principal = {
            "username": "farmer-one",
            "farmer_id": 21,
            "roles": ("FARMER",),
        }
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = principal
        fetch_report.return_value = (
            (("LOAN_ID",), ("FARMER_NAME",)),
            [(7, " =SUM(A1:A2)")],
        )

        response = _authenticated_client().get(
            reverse("download_report", args=["loans"])
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response["Content-Type"], "text/csv; charset=utf-8")
        self.assertEqual(response["Cache-Control"], "private, no-store")
        self.assertIn("agrifin_loans_report.csv", response["Content-Disposition"])
        self.assertIn(b"' =SUM(A1:A2)", response.content)
        fetch_report.assert_called_once_with(
            connection,
            "loans",
            farmer_id=21,
        )

    @patch("portal.views.services.fetch_admin_overview")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_farmer_cannot_open_admin_system_monitoring(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_admin_overview,
    ):
        connection = object()
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = {
            "username": "farmer-one",
            "farmer_id": 21,
            "roles": ("FARMER",),
        }

        response = _authenticated_client().get(reverse("admin_dashboard"))

        self.assertEqual(response.status_code, 403)
        fetch_admin_overview.assert_not_called()

    @patch("portal.views.services.fetch_analytics")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_market_officer_can_view_shared_database_analytics(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_analytics,
    ):
        connection = object()
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = {
            "username": "officer-one",
            "roles": ("MARKET_OFFICER",),
        }
        fetch_analytics.return_value = {
            "monthly_prices": [
                {"month_label": "2026-01", "median_price_rwf": Decimal("500")}
            ],
            "province_prices": [],
            "outlier_summary": [],
        }

        response = _authenticated_client().get(reverse("analytics"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Maize retail price trend")
        fetch_analytics.assert_called_once_with(connection)

    @patch("portal.views.services.fetch_forecasts")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_system_admin_can_view_saved_forecast_charts(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_forecasts,
    ):
        authenticated_connection.return_value = nullcontext(object())
        load_current_principal.return_value = {
            "username": "admin-one",
            "roles": ("SYSTEM_ADMIN",),
        }
        fetch_forecasts.return_value = [
            {
                "forecast_month": datetime(2027, 1, 1),
                "model_name": "Linear Regression",
                "predicted_price_rwf": Decimal("528.41"),
                "training_end_month": datetime(2026, 8, 1),
                "holdout_mae_rwf": Decimal("143.02"),
                "holdout_rmse_rwf": Decimal("166.65"),
                "holdout_mape_pct": Decimal("26.0644"),
                "holdout_observations": 12,
                "generated_at": datetime(2026, 12, 8),
            }
        ]

        response = _authenticated_client().get(reverse("forecasts"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Model forecast comparison")
        self.assertContains(response, "Linear Regression")
        self.assertContains(response, "528.41")

    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_farmer_can_open_reports_page(
        self,
        authenticated_connection,
        load_current_principal,
    ):
        authenticated_connection.return_value = nullcontext(object())
        load_current_principal.return_value = {
            "username": "farmer-one",
            "farmer_id": 21,
            "roles": ("FARMER",),
        }

        response = _authenticated_client().get(reverse("reports"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Download reports")
        self.assertContains(response, "Harvest report")

    @patch("portal.views.assistant.answer", return_value="Your loan is pending.")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_farmer_can_submit_a_question_to_scoped_assistant(
        self,
        authenticated_connection,
        load_current_principal,
        answer,
    ):
        connection = object()
        principal = {
            "username": "farmer-one",
            "farmer_id": 21,
            "roles": ("FARMER",),
        }
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = principal

        response = _authenticated_client().post(
            reverse("assistant"),
            {"question": "What is my loan status?"},
        )

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Your loan is pending.")
        self.assertContains(response, "Checking your data")
        answer.assert_called_once_with(
            "What is my loan status?",
            principal,
            connection,
        )

    @patch("portal.views.services.fetch_admin_overview")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_admin_dashboard_renders_live_trigger_status(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_admin_overview,
    ):
        connection = object()
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = {
            "username": "admin-one",
            "roles": ("SYSTEM_ADMIN",),
        }
        fetch_admin_overview.return_value = {
            "totals": {
                "farmer_count": 5,
                "loan_count": 5,
                "harvest_count": 5,
                "food_price_count": 150,
                "audit_count": 4,
                "active_login_count": 1,
            },
            "role_counts": [
                {"role_name": "FARMER", "active_user_count": 1},
                {"role_name": "MARKET_OFFICER", "active_user_count": 0},
                {"role_name": "SYSTEM_ADMIN", "active_user_count": 0},
            ],
            "objects": [
                {
                    "object_name": "TRG_VALIDATE_HARVEST_PRICE",
                    "object_type": "TRIGGER",
                    "status": "VALID",
                }
            ],
            "errors": [],
            "recent_audit": [],
            "missing_or_invalid_objects": [],
        }

        response = _authenticated_client().get(reverse("admin_dashboard"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "TRG_VALIDATE_HARVEST_PRICE")
        self.assertContains(response, "Expected objects valid")
        fetch_admin_overview.assert_called_once_with(connection)

    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    @patch("portal.views.services.fetch_harvest_form_options")
    @patch("portal.views.services.fetch_credit_profile")
    def test_loan_form_renders_for_a_linked_farmer(
        self,
        fetch_credit_profile,
        fetch_harvest_form_options,
        authenticated_connection,
        load_current_principal,
    ):
        principal = {
            "username": "farmer-one",
            "farmer_id": 21,
            "roles": ("FARMER",),
        }
        connection = object()
        authenticated_connection.return_value = nullcontext(connection)
        fetch_harvest_form_options.return_value = (
            [{"commodity_id": 1, "commodity_name": "Beans"}],
            [],
        )
        fetch_credit_profile.return_value = {
            "credit_score": 675,
            "recommended_interest_rate_pct": Decimal("9.5"),
            "on_time_installments": 4,
            "late_installments": 1,
            "defaulted_installments": 0,
        }
        load_current_principal.return_value = principal
        client = _authenticated_client()

        response = client.get(reverse("loan_application"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Submit application")
        self.assertContains(response, "Current recommended interest rate")
        self.assertContains(response, "9.50%")
        self.assertContains(response, "Planned commodity")
        fetch_credit_profile.assert_called_once_with(connection, 21)

    @patch("portal.views.services.fetch_harvest_form_options")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_harvest_form_renders_database_supplied_choices(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_harvest_form_options,
    ):
        principal = {
            "username": "farmer-one",
            "farmer_id": 21,
            "district_id": 8,
            "roles": ("FARMER",),
        }
        authenticated_connection.return_value = nullcontext(object())
        load_current_principal.return_value = principal
        fetch_harvest_form_options.return_value = (
            [{"commodity_id": 51, "commodity_name": "Maize"}],
            [{"season_code": "2026A"}],
        )
        client = _authenticated_client()

        response = client.get(reverse("harvest_create"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Maize")
        self.assertContains(response, "2026A")
        self.assertContains(response, "Submit harvest")

    @patch("portal.views.services.fetch_dashboard")
    @patch("portal.auth.load_current_principal")
    @patch("portal.db.authenticated_connection")
    def test_farmer_dashboard_uses_authenticated_database_identity(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_dashboard,
    ):
        principal = {
            "username": "farmer-one",
            "farmer_id": 21,
            "farmer_name": "A Farmer",
            "farmer_status": "ACTIVE",
            "district_name": "Gasabo",
            "roles": ("FARMER",),
        }
        mock_connection = object()
        authenticated_connection.return_value = nullcontext(mock_connection)
        load_current_principal.return_value = principal
        fetch_dashboard.return_value = {
            "active_loan_count": 0,
            "active_loan_amount": 0,
            "total_repaid": 0,
            "max_loan": None,
            "recent_harvests": [],
            "recent_loans": [],
            "recent_repayments": [],
        }

        client = Client()
        session = client.session
        session["app_token"] = "a" * 64
        session.save()
        client.cookies[settings.SESSION_COOKIE_NAME] = session.session_key
        response = client.get(reverse("dashboard"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "A Farmer")
        fetch_dashboard.assert_called_once_with(mock_connection, 21)


class PortalApiTests(SimpleTestCase):
    @patch("portal.api.services.fetch_district_loan_portfolio")
    @patch("portal.api.services.fetch_forecasts")
    @patch("portal.api.services.fetch_analytics")
    @patch("portal.api.services.fetch_analytics_options")
    @patch("portal.api.auth.load_current_principal")
    @patch("portal.api.db.authenticated_connection")
    def test_staff_analytics_returns_district_loan_portfolio(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_analytics_options,
        fetch_analytics,
        fetch_forecasts,
        fetch_district_loan_portfolio,
    ):
        connection = object()
        portfolio = [
            {
                "district_id": 8,
                "district_name": "Gasabo",
                "loan_count": 4,
                "approved_principal_rwf": 500000,
                "outstanding_balance_rwf": 150000,
                "defaulted_loan_count": 1,
                "disbursed_loan_default_rate_pct": 25,
            }
        ]
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = {
            "username": "officer-one",
            "farmer_id": None,
            "roles": ("MARKET_OFFICER",),
        }
        fetch_analytics_options.return_value = [{"commodity_id": 51}]
        fetch_analytics.return_value = {}
        fetch_forecasts.return_value = []
        fetch_district_loan_portfolio.return_value = portfolio

        response = _authenticated_client().get(
            reverse("api_analytics"),
            {"commodity_id": 51},
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["district_loan_portfolio"], portfolio)
        fetch_district_loan_portfolio.assert_called_once_with(connection)

    def test_api_returns_json_unauthorized_instead_of_redirecting(self):
        response = Client().get(reverse("api_dashboard"))

        self.assertEqual(response.status_code, 401)
        self.assertEqual(response.json()["error"], "Sign in to continue.")

    def test_api_login_requires_csrf_token(self):
        client = Client(enforce_csrf_checks=True)

        response = client.post(
            reverse("api_login"),
            data=json.dumps({"username": "demo", "password": "not-a-password"}),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 403)

    @override_settings(CSRF_TRUSTED_ORIGINS=["http://127.0.0.1:5173"])
    def test_api_login_accepts_session_csrf_token_from_vite_origin(self):
        client = Client(enforce_csrf_checks=True)
        session_response = client.get(reverse("api_session"))
        csrf_token = session_response.json()["csrfToken"]

        with patch("portal.api.auth.authenticate_and_create_session", return_value=None):
            response = client.post(
                reverse("api_login"),
                data=json.dumps({"username": "demo", "password": "invalid"}),
                content_type="application/json",
                HTTP_ORIGIN="http://127.0.0.1:5173",
                HTTP_X_CSRFTOKEN=csrf_token,
            )

        self.assertEqual(response.status_code, 401)
        self.assertEqual(
            response.json()["error"],
            "The username or password is incorrect.",
        )

    @patch("portal.api.services.fetch_harvest_form_options")
    @patch("portal.api.services.fetch_report")
    @patch("portal.api.auth.load_current_principal")
    @patch("portal.api.db.authenticated_connection")
    def test_farmer_harvest_api_uses_linked_id_not_query_parameter(
        self,
        authenticated_connection,
        load_current_principal,
        fetch_report,
        fetch_harvest_form_options,
    ):
        connection = object()
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = {
            "username": "farmer-one",
            "farmer_id": 21,
            "roles": ("FARMER",),
        }
        fetch_harvest_form_options.return_value = ([], [])
        fetch_report.return_value = ((("HARVEST_ID",),), [])

        response = _authenticated_client().get(
            reverse("api_farmer_harvests"), {"farmer_id": 999}
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            fetch_report.call_args_list,
            [
                call(connection, "harvests", farmer_id=21),
                call(connection, "sales", farmer_id=21),
            ],
        )

    @patch("portal.api.services.apply_for_loan")
    @patch("portal.api.auth.load_current_principal")
    @patch("portal.api.db.authenticated_connection")
    def test_officer_cannot_submit_farmer_loan_application(
        self,
        authenticated_connection,
        load_current_principal,
        apply_for_loan,
    ):
        authenticated_connection.return_value = nullcontext(object())
        load_current_principal.return_value = {
            "username": "officer-one",
            "farmer_id": None,
            "roles": ("MARKET_OFFICER",),
        }

        response = _authenticated_client().post(
            reverse("api_farmer_loans"),
            data=json.dumps({"amount": "1000", "interest_rate": "10"}),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 403)
        apply_for_loan.assert_not_called()

    @patch("portal.api.services.create_app_user", return_value=45)
    @patch("portal.api.make_password", return_value="encoded-password-hash")
    @patch("portal.api.auth.load_current_principal")
    @patch("portal.api.db.authenticated_connection")
    def test_admin_api_hashes_password_before_package_call(
        self,
        authenticated_connection,
        load_current_principal,
        make_password,
        create_app_user,
    ):
        connection = object()
        authenticated_connection.return_value = nullcontext(connection)
        load_current_principal.return_value = {
            "username": "admin-one",
            "farmer_id": None,
            "roles": ("SYSTEM_ADMIN",),
        }

        response = _authenticated_client().post(
            reverse("api_admin_users"),
            data=json.dumps(
                {
                    "username": "officer-two",
                    "password": "a-long-demo-password",
                    "role_name": "MARKET_OFFICER",
                    "farmer_id": None,
                }
            ),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 201)
        make_password.assert_called_once_with("a-long-demo-password")
        self.assertEqual(create_app_user.call_args.args[2], "encoded-password-hash")

    @patch("portal.api.auth.load_current_principal")
    @patch("portal.api.db.authenticated_connection")
    def test_admin_update_rejects_non_string_json_status(
        self,
        authenticated_connection,
        load_current_principal,
    ):
        authenticated_connection.return_value = nullcontext(object())
        load_current_principal.return_value = {
            "username": "admin-one",
            "farmer_id": None,
            "roles": ("SYSTEM_ADMIN",),
        }

        response = _authenticated_client().patch(
            reverse("api_admin_update_user", args=[9]),
            data=json.dumps({"status": []}),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 400)
        self.assertIn("error", response.json())


def _authenticated_client():
    client = Client()
    session = client.session
    session["app_token"] = "a" * 64
    session.save()
    client.cookies[settings.SESSION_COOKIE_NAME] = session.session_key
    return client
