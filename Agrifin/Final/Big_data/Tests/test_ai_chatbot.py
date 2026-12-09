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
    validate_generated_sql,
)


ALLOWED_OBJECTS = frozenset(
    {"FARMERS", "HARVESTS", "LOANS", "REPAYMENTS", "FOOD_PRICES"}
)
SCHEMA = DatabaseSchema(
    owner="LECTURER",
    object_names=ALLOWED_OBJECTS,
    description=(
        "LECTURER.FARMERS (FARMER_ID NUMBER, NAME VARCHAR2)\n"
        "LECTURER.HARVESTS (FARMER_ID NUMBER, QUANTITY_KG NUMBER)\n"
        "LECTURER.LOANS (FARMER_ID NUMBER, AMOUNT NUMBER)\n"
        "LECTURER.REPAYMENTS (LOAN_ID NUMBER, AMOUNT_PAID NUMBER)"
    ),
)


class GeneratedSqlValidationTests(unittest.TestCase):
    def test_accepts_multi_table_history_query_with_cte(self) -> None:
        sql = """
        WITH repayment_totals AS (
            SELECT l.farmer_id, SUM(r.amount_paid) AS total_repaid
            FROM LECTURER.LOANS l
            JOIN LECTURER.REPAYMENTS r ON r.loan_id = l.loan_id
            GROUP BY l.farmer_id
        )
        SELECT f.name, SUM(h.quantity_kg) AS total_harvest_kg,
               SUM(l.amount) AS loan_principal,
               NVL(rt.total_repaid, 0) AS total_repaid
        FROM LECTURER.FARMERS f
        LEFT JOIN LECTURER.HARVESTS h ON h.farmer_id = f.farmer_id
        LEFT JOIN LECTURER.LOANS l ON l.farmer_id = f.farmer_id
        LEFT JOIN repayment_totals rt ON rt.farmer_id = f.farmer_id
        GROUP BY f.name, rt.total_repaid
        """

        validated = validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

        self.assertIn("LECTURER.FARMERS", validated)
        self.assertIn("LECTURER.REPAYMENTS", validated)

    def test_rejects_dml_and_ddl(self) -> None:
        for sql in (
            "DELETE FROM LECTURER.FARMERS",
            "UPDATE LECTURER.FARMERS SET status = 'INACTIVE'",
            "DROP TABLE LECTURER.FARMERS",
        ):
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_rejects_multiple_statements(self) -> None:
        sql = "SELECT name FROM LECTURER.FARMERS; DELETE FROM LECTURER.FARMERS"

        with self.assertRaisesRegex(ValueError, "forbidden construct"):
            validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_qualifies_allowlisted_unqualified_tables(self) -> None:
        validated = validate_generated_sql(
            "SELECT name FROM FARMERS",
            "LECTURER",
            ALLOWED_OBJECTS,
        )

        self.assertIn("FROM LECTURER.FARMERS", validated)

    def test_rejects_other_schema_or_unapproved_objects(self) -> None:
        for sql in (
            "SELECT name FROM OTHER.FARMERS",
            "SELECT name FROM LECTURER.SECRET_TABLE",
            "SELECT name FROM SECRET_TABLE",
        ):
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_rejects_system_objects_and_package_calls(self) -> None:
        for sql in (
            "SELECT username FROM SYS.USER_USERS",
            "SELECT DBMS_LOCK.SLEEP(1) FROM LECTURER.FARMERS",
            "SELECT name FROM LECTURER.FARMERS FOR UPDATE",
        ):
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                validate_generated_sql(sql, "LECTURER", ALLOWED_OBJECTS)

    def test_rejects_select_without_an_approved_table(self) -> None:
        with self.assertRaisesRegex(ValueError, "at least one approved"):
            validate_generated_sql("SELECT 1", "LECTURER", ALLOWED_OBJECTS)


class NaturalLanguageQueryTests(unittest.TestCase):
    def test_free_form_question_is_sent_for_query_planning(self) -> None:
        question = "Compare Farmer A's harvest value with loans and repayments"
        model_response = json.dumps(
            {
                "sql": (
                    "SELECT f.name, SUM(h.quantity_kg) AS harvest_kg "
                    "FROM LECTURER.FARMERS f "
                    "LEFT JOIN LECTURER.HARVESTS h "
                    "ON h.farmer_id = f.farmer_id "
                    "GROUP BY f.name"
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
        self.assertIn("LECTURER.HARVESTS", plan.sql)
        user_message = chat.call_args.args[0][1]["content"]
        self.assertEqual(json.loads(user_message)["question"], question)

    def test_ambiguous_request_returns_clarification_without_sql(self) -> None:
        model_response = json.dumps(
            {
                "sql": "SELECT COUNT(*) FROM LECTURER.MARKETS",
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
                "sql": "SELECT COUNT(*) FROM LECTURER.MARKETS",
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
