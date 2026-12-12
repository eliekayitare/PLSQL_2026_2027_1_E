"""Read-only FindBack AI route and Oracle package integration."""

import oracledb
from flask import Blueprint, current_app, jsonify, request

from backend.common.database import get_db_connection, login_required
from backend.prediction.forecasting import format_lost_report_forecast_answer, get_lost_report_forecast

bp = Blueprint("assistant", __name__)


def ask_findback_ai(question):
    connection = get_db_connection()

    try:
        with connection.cursor() as cursor:
            answer = cursor.var(oracledb.DB_TYPE_CLOB)

            cursor.callproc(
                "FB_AI_PKG.PR_ASK_AI",
                [question, answer],
            )

            result = answer.getvalue()

            return (
                result.read()
                if result
                else "The assistant returned no answer."
            )

    finally:
        connection.close()


@bp.route("/ask", methods=["POST"])
@login_required
def ask():
    # Business rule: only signed-in users can query the read-only AI assistant.

    data = request.get_json(silent=True) or {}
    question = data.get("question", "")

    if not isinstance(question, str):
        return jsonify({
            "answer": "Please enter a valid text question."
        }), 400

    question = question.strip()

    if not question:
        return jsonify({
            "answer": "Please enter a question."
        }), 400

    if len(question) > 1000:
        return jsonify({
            "answer": "Please keep your question under 1,000 characters."
        }), 400

    normalized_question = question.casefold()
    if any(
        term in normalized_question
        for term in (
            "forecast",
            "prediction",
            "predict",
            "moving average",
            "linear regression",
        )
    ):
        try:
            return jsonify({
                "answer": format_lost_report_forecast_answer(
                    get_lost_report_forecast()
                )
            })
        except Exception:
            current_app.logger.error("Lost-report forecast could not be loaded from Oracle.")
            return jsonify({
                "answer": "The lost-report forecast is currently unavailable."
            }), 503

    try:
        return jsonify({
            "answer": ask_findback_ai(question)
        })

    except Exception:
        current_app.logger.exception("FindBack AI request failed")

        return jsonify({
            "answer": "The FindBack assistant is currently unavailable."
        }), 500
