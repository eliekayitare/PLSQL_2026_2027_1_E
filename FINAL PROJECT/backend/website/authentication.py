"""Login and logout routes."""

from hmac import compare_digest

import oracledb
from flask import Blueprint, abort, current_app, redirect, render_template, request, session, url_for
from werkzeug.security import check_password_hash

from backend.common.database import get_db_connection

bp = Blueprint("auth", __name__)


@bp.route("/login", methods=["GET", "POST"])
def login():
    # Business rule:
    # Users must authenticate before accessing protected pages.
    # A GET request displays the login form unless already signed in.

    if request.method == "GET":
        if session.get("user_id"):
            return redirect(url_for("dashboard.home"))

        return render_template("website/login.html")

    email = request.form.get("email", "").strip().lower()
    password = request.form.get("password", "")

    if not email or not password:
        return render_template(
            "website/login.html",
            error="Enter your email and password.",
        )

    connection = None

    try:
        connection = get_db_connection()

        with connection.cursor() as cursor:
            cursor.execute(
                """
                SELECT USER_ID, FULL_NAME, PASSWORD_HASH, ACCOUNT_STATUS
                FROM USERS
                WHERE LOWER(TRIM(EMAIL)) = :email
                """,
                {"email": email},
            )

            user = cursor.fetchone()

            if (
                user is None
                or not user[2]
                or user[3] != "ACTIVE"
                or not check_password_hash(user[2], password)
            ):
                return render_template(
                    "website/login.html",
                    error="Invalid email or password.",
                )

            user_id, full_name = user[0], user[1]

            cursor.execute(
                """
                SELECT R.ROLE_NAME
                FROM USER_ROLES UR
                JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
                WHERE UR.USER_ID = :user_id
                """,
                {"user_id": user_id},
            )

            roles = [row[0] for row in cursor.fetchall()]

        # Create a fresh session after successful authentication.
        session.clear()
        session["user_id"] = user_id
        session["full_name"] = full_name
        session["roles"] = roles

        return redirect(url_for("dashboard.home"))

    except (oracledb.Error, RuntimeError) as error:
        # Keep Oracle credentials and connection details out of the page and logs.
        current_app.logger.warning(
            "Login unavailable because the Oracle connection failed (%s).",
            type(error).__name__,
        )
        return render_template(
            "website/login.html",
            error="Sign-in is temporarily unavailable because the app cannot reach Oracle. Check the Oracle settings in this PowerShell session.",
        ), 503

    except Exception:
        current_app.logger.exception("Login failed due to a server error.")
        abort(500)

    finally:
        if connection is not None:
            connection.close()


@bp.route("/logout", methods=["POST"])
def logout():
    # Business rule: logging out clears the user's authenticated session.
    form_token = request.form.get("csrf_token", "")
    session_token = session.get("logout_csrf_token", "")

    if not form_token or not session_token or not compare_digest(
        form_token,
        session_token,
    ):
        abort(400)

    session.clear()
    return redirect(url_for("auth.login"))
