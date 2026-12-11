"""Local INSY 8311 dashboard. Oracle packages authorize every database action."""

import csv
import os
import re
import secrets
from contextlib import contextmanager
from datetime import timedelta
from hmac import compare_digest
from time import monotonic

import oracledb
from flask import Flask, abort, redirect, render_template, request, session, url_for

from import_data.staging import stage_sample

from .ask_data import NO_ANSWER, ask_project

app = Flask(__name__)
app.config.update(
    SECRET_KEY=secrets.token_hex(32),
    SESSION_COOKIE_SAMESITE="Lax",
    PERMANENT_SESSION_LIFETIME=timedelta(hours=1),
    MAX_CONTENT_LENGTH=16384,
)
DSN = os.environ.get("SOCIAL_ORACLE_DSN", "localhost:1521/XEPDB1")
REPORT = "SOCIAL_28036.REPORT_PKG."
ADMIN = "SOCIAL_28036.ADMIN_PKG."
REPORTS = {
    "show_top_tweets": "Top tweets",
    "show_top_hashtags": "Ranked hashtags",
    "show_engagement_by_time": "Posting times",
    "show_engagement_by_language": "Languages",
    "show_daily_engagement": "Daily engagement",
    "show_forecasts": "Saved forecasts and alerts",
}
ACTIONS = {
    "compare": (REPORT + "show_forecast_comparison", (), False, "Compare forecast methods"),
    "forecast": (REPORT + "generate_forecast", (), True, "Generate forecast"),
    "batches": (ADMIN + "show_batches", (), False, "Recent batches"),
    "import": (ADMIN + "show_import", ("batch",), False, "Import totals"),
    "rejections": (ADMIN + "show_rejections", ("batch",), False, "Rejected rows"),
    "approve": (ADMIN + "approve_batch", ("batch",), True, "Approve batch"),
    "clean": (ADMIN + "clean_batch", ("batch",), True, "Clean batch"),
    "hashtags": (ADMIN + "link_hashtags", ("batch",), True, "Load hashtags"),
    "history": (ADMIN + "show_history", (), False, "Audit history"),
    "user": (ADMIN + "set_user_access", ("username", "role", "active"), True, "Update access"),
}

# Credentials live in server memory for this local demo. The cookie contains
# only a random session ID and CSRF token. Each Oracle call keeps SESSION_USER.
logins = {}


def saved_login():
    key = session.get("login")
    login = logins.get(key)
    if login and login[2] > monotonic():
        return login[:2]
    logins.pop(key, None)
    session.pop("login", None)
    return None


@contextmanager
def database(login):
    with oracledb.connect(user=login[0], password=login[1], dsn=DSN) as connection:
        with connection.cursor() as cursor:
            yield connection, cursor


def report_output(cursor, procedure, args=()):
    cursor.callproc("DBMS_OUTPUT.ENABLE", [None])
    cursor.callproc(procedure, list(args))
    line = cursor.var(str, size=32767)
    status = cursor.var(int)
    rows = []
    while True:
        cursor.callproc("DBMS_OUTPUT.GET_LINE", [line, status])
        if status.getvalue():
            return rows
        rows.append(line.getvalue() or "")


def charts(connection, cursor):
    with connection.cursor() as daily, connection.cursor() as tags:
        cursor.callproc(REPORT + "chart_data", [daily, tags])
        days = daily.fetchall()
        hashtags = tags.fetchall()
    largest_day = max((avg for _, _, avg in days), default=0) or 1
    largest_tag = max((likes + retweets for _, likes, retweets in hashtags), default=0) or 1
    return {
        "days": [(day, count, avg, 100 * avg / largest_day) for day, count, avg in days],
        "tags": [(tag, likes, retweets, 100 * likes / largest_tag, 100 * retweets / largest_tag)
                 for tag, likes, retweets in hashtags],
        "tweets": sum(count for _, count, _ in days),
        "peak": max(days, key=lambda row: row[2], default=None),
    }


def database_error(exc):
    detail = exc.args[0]
    code = getattr(detail, "code", 0)
    if 20000 <= code <= 20999 or code in (1017, 28000, 28001):
        return detail.message.splitlines()[0]
    app.logger.warning("Oracle operation failed (%s)", getattr(detail, "full_code", code))
    return "Oracle could not complete the request. Check XEPDB1 and the project setup scripts."


ASK_SCOPE = (
    "I’m designed to help with this Social Engagement project, including tweets, "
    "hashtags, engagement trends, and forecasts."
)


def route_question(question):
    """Choose one Oracle report or a reply that needs no report."""
    words = " ".join(re.findall(r"\w+", question.casefold()))
    greeting = re.match(
        r"^(good (?:morning|afternoon|evening|day)|(?:hello|hi|hey)(?: there)?|hiya|greetings)\b",
        words,
    )
    if greeting:
        words = words[greeting.end():].strip()
    if re.fullmatch(r"how (?:are you(?: doing)?|s it going)(?: today)?", words):
        return None, f"I’m doing well, thanks for asking! {ASK_SCOPE}"
    if greeting and not words:
        return None, f"{greeting[0].capitalize()}! {ASK_SCOPE}"
    if re.search(r"\b(?:followers?|usernames?|authors?|who (?:posted|wrote|authored))\b", words):
        return None, NO_ANSWER
    if "hashtag" in words and (
        "how many hashtags" in words or "total number of hashtags" in words
    ):
        return None, NO_ANSWER

    sources = (
        (r"hashtags?", "show_top_hashtags"),
        (r"forecasts?|predictions?|predicted|alerts?", "show_forecasts"),
        (r"languages?", "show_engagement_by_language"),
        (r"posting times?|posting hours?", "show_engagement_by_time"),
        (r"daily|engagement trends?", "show_daily_engagement"),
        (r"tweets?|likes|retweets|replies|(?:top|best) posts?", "show_top_tweets"),
    )
    if re.search(r"\bhours?\b", words) and re.search(r"\b(?:engagement|post|posting)\b", words):
        return "show_engagement_by_time", None
    if re.search(r"\bdays?\b", words) and re.search(r"\b(?:engagement|post|posting)\b", words):
        return "show_daily_engagement", None
    for keywords, procedure in sources:
        if re.search(rf"\b(?:{keywords})\b", words):
            return procedure, None
    if re.search(r"\bposts?\b", words) and "engagement" in words:
        return "show_top_tweets", None
    return None, f"Thanks for asking! {ASK_SCOPE}"


def question_facts(cursor, procedure):
    """Read the data rows from the selected Oracle report."""
    lines = [line for line in report_output(cursor, REPORT + procedure) if " | " in line]
    if lines and procedure == "show_top_hashtags":
        lines[0] = "First by combined likes and retweets: " + lines[0]
    if lines and procedure == "show_daily_engagement":
        # The daily report already includes rounded Oracle averages.
        scores = [float(line.rsplit(": ", 1)[1].replace(",", ".")) for line in lines]
        highest = max(scores)
        peaks = [line for line, score in zip(lines, scores) if score == highest]
        lines.insert(0, "Highest daily average in this sample: " + "; ".join(peaks))
    return [(REPORTS[procedure], line) for line in lines]


@app.before_request
def check_form():
    for key, login in list(logins.items()):
        if login[2] <= monotonic():
            logins.pop(key, None)
    if "csrf" not in session:
        session["csrf"] = secrets.token_urlsafe(32)
    if request.method == "POST" and not compare_digest(
        session["csrf"].encode(), request.form.get("csrf", "").encode()
    ):
        abort(400)


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "GET":
        return render_template("login.html")
    username = request.form.get("username", "").strip().upper()
    password = request.form.get("password", "")
    try:
        with database((username, password)) as (_, cursor):
            cursor.callfunc(REPORT + "current_role", str)
    except oracledb.Error as exc:
        return render_template("login.html", error=database_error(exc)), 400
    logins.pop(session.get("login"), None)
    session.clear()
    session.permanent = True
    session["login"] = secrets.token_urlsafe(32)
    logins[session["login"]] = (username, password, monotonic() + 3600)
    return redirect(url_for("dashboard"), code=303)


@app.post("/logout")
def logout():
    logins.pop(session.get("login"), None)
    session.clear()
    return redirect(url_for("login"), code=303)


@app.route("/", methods=["GET", "POST"])
def dashboard():
    credentials = saved_login()
    if not credentials:
        return redirect(url_for("login"), code=303)
    role, error, result, title = None, None, [], None
    question = ""
    data = None
    candidates = None
    reports = {}
    try:
        with database(credentials) as (connection, cursor):
            role = cursor.callfunc(REPORT + "current_role", str)
            if request.method == "POST":
                action = request.form.get("action")
                if action == "ask":
                    question = request.form.get("question", "").strip()
                    title = "Answer from the data"
                    if not question or len(question) > 400:
                        error = "Enter a question of up to 400 characters."
                    else:
                        procedure, reply = route_question(question)
                        if procedure:
                            candidates = question_facts(cursor, procedure)
                        else:
                            result = [reply]
                elif action in ("stage", "stage_test"):
                    title = "Stage sample CSV"
                    test_mode = action == "stage_test"
                    # START_IMPORT checks the administrator role in Oracle.
                    batch_id, count = stage_sample(cursor, test_mode=test_mode)
                    if test_mode:
                        connection.rollback()
                        result = [f"PASS: Staged {count} row through PL/SQL and rolled it back."]
                    else:
                        connection.commit()
                        result = [f"Batch {batch_id}: {count:,} raw rows staged.",
                                  "Use this batch ID to approve and clean the import."]
                else:
                    procedure, fields, writes, title = ACTIONS.get(action, (None, (), False, None))
                    if not procedure:
                        abort(400)
                    args = [request.form.get(field, "").strip() for field in fields]
                    if fields == ("batch",):
                        if not re.fullmatch(r"[0-9]{1,12}", args[0]):
                            error = "Enter a numeric batch ID."
                        else:
                            args[0] = int(args[0])
                    if not error:
                        result = report_output(cursor, procedure, args)
                        if writes:
                            connection.commit()
                        if not result:
                            result = ["Action completed." if writes else "No records found."]
            else:
                data = charts(connection, cursor)
                reports = {title: report_output(cursor, REPORT + procedure)
                           for procedure, title in REPORTS.items()}
    except oracledb.Error as exc:
        error = database_error(exc)
    except (OSError, ValueError, csv.Error, KeyError) as exc:
        app.logger.warning("Could not process the sample: %s", exc)
        error = "Could not process import_data/tweets_ai_sample.csv. Check the sample file and try again."

    if candidates is not None:
        result = ask_project(question, candidates).splitlines()
    return render_template("dashboard.html", username=credentials[0], role=role,
                           data=data, reports=reports, error=error, result=result,
                           title=title, question=question)


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5001)
