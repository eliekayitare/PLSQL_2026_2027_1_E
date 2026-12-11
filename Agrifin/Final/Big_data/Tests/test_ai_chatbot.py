from contextlib import redirect_stdout
from io import StringIO
import json
import os
import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from ai_assistant.ai_chatbot import (
    DatabaseSchema,
    QueryPlan,
    _local_ollama_url,
    _ollama_chat,
    _schema_owner,
    answer_question,
    answer_farmer_question,
    chat,
    generate_query,
    get_ai_connection,
    read_database_schema,
    validate_generated_sql,
)


ALLOWED_OBJECTS = frozenset(
    {
        "V_AI_BUSINESS_RULES",
        "V_AI_DISTRICT_LOAN_PORTFOLIO",
        "V_AI_FARMER_ELIGIBILITY",
        "V_AI_FOOD_PRICES",
        "V_AI_MARKETS",
        "V_AI_MARKET_INTELLIGENCE",
        "V_AI_MAIZE_PREDICTIONS",
        "V_AI_SCREENING_SUMMARY",
    }
)
SCHEMA = DatabaseSchema(
    owner="LECTURER",
    object_names=ALLOWED_OBJECTS,
    description=(
        "LECTURER.V_AI_FOOD_PRICES "
        "(PROVINCE_NAME VARCHAR2, COMMODITY_NAME VARCHAR2, MEDIAN_PRICE_RWF NUMBER)\n"
        "LECTURER.V_AI_MARKETS "
        "(PROVINCE_NAME VARCHAR2, REGISTERED_MARKET_COUNT NUMBER)\n"
        "LECTURER.V_AI_FARMER_ELIGIBILITY "
        "(FARMER_TOKEN VARCHAR2, INDICATIVE_MAX_LOAN_RWF NUMBER)"
    ),
)


class GeneratedSqlValidationTests(unittest.TestCase):
    def test_schema_metadata_is_restricted_to_curated_views(self) -> None:
        class FakeCursor:
            sql = ""

            def execute(self, sql, _parameters):
                self.sql = sql

            def fetchall(self):
                return [
                    ("V_AI_MARKETS", "PROVINCE_NAME", "VARCHAR2", "N"),
                    ("MARKETS", "MARKET_ID", "NUMBER", "N"),
                ]

        cursor = FakeCursor()
        schema = read_database_schema(cursor, "LECTURER")

        self.assertIn("'V_AI_MARKETS'", cursor.sql)
        self.assertNotIn("'MARKETS'", cursor.sql)
        self.assertEqual(schema.object_names, {"V_AI_MARKETS"})
        self.assertNotIn("LECTURER.MARKETS", schema.description)

    def test_accepts_multi_table_history_query_with_cte(self) -> None:
        sql = """
        WITH price_summary AS (
            SELECT province_name, SUM(observation_count) AS price_observations
            FROM LECTURER.V_AI_FOOD_PRICES
            GROUP BY province_name
        )
        SELECT p.province_name, p.price_observations,
               m.registered_market_count
        FROM price_summary p
        JOIN LECTURER.V_AI_MARKETS m ON m.province_name = p.province_name
        """

        validated = validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

        self.assertIn("LECTURER.V_AI_FOOD_PRICES", validated)
        self.assertIn("LECTURER.V_AI_MARKETS", validated)

    def test_rejects_dml_and_ddl(self) -> None:
        for sql in (
            "DELETE FROM LECTURER.V_AI_FARMER_ELIGIBILITY",
            "UPDATE LECTURER.V_AI_FOOD_PRICES SET median_price_rwf = 0",
            "DROP TABLE LECTURER.V_AI_FOOD_PRICES",
        ):
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_rejects_multiple_statements(self) -> None:
        sql = (
            "SELECT province_name FROM LECTURER.V_AI_MARKETS; "
            "DELETE FROM LECTURER.V_AI_MARKETS"
        )

        with self.assertRaisesRegex(ValueError, "forbidden construct"):
            validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_qualifies_allowlisted_unqualified_tables(self) -> None:
        validated = validate_generated_sql(
            "SELECT province_name FROM V_AI_MARKETS",
            "LECTURER",
            ALLOWED_OBJECTS,
        )

        self.assertIn("FROM LECTURER.V_AI_MARKETS", validated)

    def test_rejects_other_schema_or_unapproved_objects(self) -> None:
        for sql in (
            "SELECT name FROM OTHER.V_AI_MARKETS",
            "SELECT name FROM LECTURER.SECRET_TABLE",
            "SELECT name FROM SECRET_TABLE",
            "SELECT name FROM LECTURER.MARKETS",
            "SELECT name FROM LECTURER.FOOD_PRICES",
        ):
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_rejects_system_objects_and_package_calls(self) -> None:
        for sql in (
            "SELECT username FROM SYS.USER_USERS",
            "SELECT DBMS_LOCK.SLEEP(1) FROM LECTURER.V_AI_MARKETS",
            "SELECT province_name FROM LECTURER.V_AI_MARKETS FOR UPDATE",
        ):
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_rejects_select_without_an_approved_table(self) -> None:
        with self.assertRaisesRegex(ValueError, "at least one approved"):
            validate_generated_sql("SELECT 1", "LECTURER", ALLOWED_OBJECTS)

    def test_base_tables_are_rejected_even_if_passed_as_allowed_objects(self) -> None:
        with self.assertRaisesRegex(ValueError, "curated view"):
            validate_generated_sql(
                "SELECT market_id FROM LECTURER.MARKETS",
                "LECTURER",
                ALLOWED_OBJECTS | {"MARKETS"},
            )


class NaturalLanguageQueryTests(unittest.TestCase):
    def test_free_form_question_is_sent_for_query_planning(self) -> None:
        question = "Compare Farmer A's harvest value with loans and repayments"
        model_response = json.dumps(
            {
                "sql": (
                    "SELECT farmer_token, recent_harvest_count, loan_count, "
                    "total_repaid_rwf "
                    "FROM LECTURER.V_AI_FARMER_ELIGIBILITY"
                ),
                "clarification": None,
                "out_of_scope": False,
            }
        )
        with patch(
            "ai_assistant.ai_chatbot._ollama_chat",
            return_value=model_response,
        ) as chat:
            plan = generate_query(question, SCHEMA)

        self.assertIsInstance(plan.sql, str)
        assert plan.sql is not None
        self.assertIn("LECTURER.V_AI_FARMER_ELIGIBILITY", plan.sql)
        user_message = chat.call_args.args[0][1]["content"]
        self.assertEqual(json.loads(user_message)["question"], question)

    def test_ambiguous_request_returns_clarification_without_sql(self) -> None:
        model_response = json.dumps(
            {
                "sql": "SELECT COUNT(*) FROM LECTURER.V_AI_MARKETS",
                "clarification": "Which farmer do you mean?",
                "out_of_scope": False,
            }
        )
        with patch("ai_assistant.ai_chatbot._ollama_chat", return_value=model_response):
            plan = generate_query("Show that farmer's history", SCHEMA)

        self.assertIsNone(plan.sql)
        self.assertEqual(plan.clarification, "Which farmer do you mean?")

    def test_planner_does_not_repeat_question_as_clarification(self) -> None:
        question = "How many markets do we have?"
        model_response = json.dumps(
            {
                "sql": None,
                "clarification": question,
                "out_of_scope": False,
            }
        )
        with patch("ai_assistant.ai_chatbot._ollama_chat", return_value=model_response):
            plan = generate_query(question, SCHEMA)

        self.assertIsNotNone(plan.clarification)
        self.assertNotEqual(plan.clarification, question)

    def test_unsafe_model_sql_returns_plain_language_clarification(self) -> None:
        model_response = json.dumps(
            {
                "sql": "DELETE FROM LECTURER.FARMERS",
                "clarification": None,
                "out_of_scope": False,
            }
        )
        with patch("ai_assistant.ai_chatbot._ollama_chat", return_value=model_response):
            plan = generate_query("Remove inactive farmers", SCHEMA)

        self.assertIsNone(plan.sql)
        self.assertIn("couldn't safely build a database query", plan.clarification)

    def test_out_of_scope_question_is_flagged_without_sql(self) -> None:
        model_response = json.dumps(
            {
                "sql": "SELECT COUNT(*) FROM LECTURER.V_AI_MARKETS",
                "clarification": None,
                "out_of_scope": True,
            }
        )
        with patch("ai_assistant.ai_chatbot._ollama_chat", return_value=model_response):
            plan = generate_query("How many countries are there in the world?", SCHEMA)

        self.assertTrue(plan.out_of_scope)
        self.assertIsNone(plan.sql)

    def test_out_of_scope_question_gets_scope_message_without_query(self) -> None:
        plan = QueryPlan(sql=None, out_of_scope=True)
        with patch("ai_assistant.ai_chatbot.fetch_context", return_value=(plan, None)):
            answer = answer_question("How many countries are there in the world?")

        self.assertIn("outside my scope", answer)
        self.assertNotIn("SELECT", answer)

    def test_farmer_assistant_uses_only_the_supplied_personal_context(self) -> None:
        context = {
            "farmer": {"name": "Demo Farmer"},
            "recent_loans": [{"amount": 1000, "status": "PENDING"}],
        }
        with patch(
            "ai_assistant.ai_chatbot._ollama_chat",
            return_value="Your loan application is pending.",
        ) as chat:
            answer = answer_farmer_question("What is my loan status?", context)

        self.assertEqual(answer, "Your loan application is pending.")
        system_message, user_message = chat.call_args.args[0]
        self.assertIn(
            "Do not reveal or infer another farmer's data",
            system_message["content"],
        )
        self.assertEqual(
            json.loads(user_message["content"])["farmer_context"],
            context,
        )
        self.assertEqual(chat.call_args.kwargs["num_predict"], 128)

    def test_loan_limit_question_uses_enforced_cap_without_model_call(self) -> None:
        context = {
            "farmer": {"status": "ACTIVE"},
            "summary": {"maximum_loan_rwf": 12500.5},
        }
        with patch("ai_assistant.ai_chatbot._ollama_chat") as chat:
            answer = answer_farmer_question(
                "How much can I apply for a loan?",
                context,
            )

        self.assertIn("RWF 12,500.50", answer)
        self.assertIn("BR3 cap", answer)
        self.assertIn("does not subtract existing loan principal", answer)
        chat.assert_not_called()

    def test_loan_limit_question_explains_missing_two_season_history(self) -> None:
        context = {
            "farmer": {"status": "ACTIVE"},
            "summary": {"maximum_loan_rwf": None},
        }
        with patch("ai_assistant.ai_chatbot._ollama_chat") as chat:
            answer = answer_farmer_question(
                "How much can I apply for a loan?",
                context,
            )

        self.assertIn("two latest configured seasons", answer)
        self.assertIn("can’t calculate or accept", answer)
        chat.assert_not_called()

    def test_interactive_chat_accepts_question_and_exit_command(self) -> None:
        question = "Count farmers by status"
        output = StringIO()
        with (
            patch.dict(
                os.environ,
                {
                    "AI_ORACLE_USER": "AI_ANALYST",
                    "AI_ORACLE_PASSWORD": "test-only",
                    "AI_ORACLE_DSN": "localhost:1521/XEPDB1",
                    "AI_ORACLE_SCHEMA": "LECTURER",
                    "OLLAMA_MODEL": "test-model",
                },
            ),
            patch("builtins.input", side_effect=[question, "exit"]),
            patch(
                "ai_assistant.ai_chatbot.answer_question",
                return_value="There are three active farmers.",
            ) as answer,
            redirect_stdout(output),
        ):
            chat()

        answer.assert_called_once_with(question)
        self.assertIn("There are three active farmers.", output.getvalue())
        self.assertNotIn("SELECT", output.getvalue())
        self.assertNotIn("farmer_count", output.getvalue())
        self.assertIn("Chat ended.", output.getvalue())

    def test_interactive_chat_lists_missing_settings_before_prompt(self) -> None:
        output = StringIO()
        with (
            patch.dict(os.environ, {}, clear=True),
            patch("builtins.input") as input_prompt,
            redirect_stdout(output),
        ):
            chat()

        input_prompt.assert_not_called()
        self.assertIn("AI_ORACLE_SCHEMA", output.getvalue())
        self.assertIn("OLLAMA_MODEL", output.getvalue())


class ConfigurationTests(unittest.TestCase):
    def test_ollama_requests_keep_model_warm_and_bound_output(self) -> None:
        response = MagicMock()
        response.__enter__.return_value = response
        response.read.return_value = json.dumps(
            {"message": {"content": '{"ok": true}'}}
        ).encode("utf-8")
        with (
            patch.dict(os.environ, {"OLLAMA_MODEL": "test-model"}),
            patch("ai_assistant.ai_chatbot.urlopen", return_value=response) as urlopen,
        ):
            content = _ollama_chat(
                [{"role": "user", "content": "test"}],
                json_mode=True,
                num_predict=96,
            )

        payload = json.loads(urlopen.call_args.args[0].data)
        self.assertEqual(content, '{"ok": true}')
        self.assertEqual(payload["keep_alive"], "30m")
        self.assertEqual(payload["options"]["num_predict"], 96)
        self.assertEqual(payload["options"]["temperature"], 0)

    def test_ollama_timeout_returns_actionable_error(self) -> None:
        with (
            patch.dict(os.environ, {"OLLAMA_MODEL": "test-model"}),
            patch("ai_assistant.ai_chatbot.urlopen", side_effect=TimeoutError),
            self.assertRaisesRegex(RuntimeError, "did not respond within 300 seconds"),
        ):
            _ollama_chat([{"role": "user", "content": "test"}])

    def test_non_loopback_ollama_endpoint_is_rejected(self) -> None:
        with patch.dict(os.environ, {"OLLAMA_BASE_URL": "https://example.com"}):
            with self.assertRaisesRegex(ValueError, "local HTTP endpoint"):
                _local_ollama_url()

    def test_invalid_schema_identifier_is_rejected(self) -> None:
        with patch.dict(os.environ, {"AI_ORACLE_SCHEMA": "LECTURER; DROP USER X"}):
            with self.assertRaisesRegex(ValueError, "simple Oracle schema name"):
                _schema_owner()

    def test_database_connection_never_falls_back_to_lecturer_credentials(self) -> None:
        with patch.dict(os.environ, {}, clear=True):
            with self.assertRaisesRegex(RuntimeError, "dedicated read-only"):
                get_ai_connection()


if __name__ == "__main__":
    unittest.main()
