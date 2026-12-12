"""Dashboard page route."""

import secrets

from flask import Blueprint, render_template, session

from backend.common.database import login_required
from backend.analysis.analytics import get_dashboard_data

bp = Blueprint("dashboard", __name__)



@bp.route("/")
@login_required
def home():
    # Business rule: only authenticated users may view the dashboard.
    if "logout_csrf_token" not in session:
        session["logout_csrf_token"] = secrets.token_urlsafe(32)

    return render_template(
        "website/dashboard.html",
        full_name=session.get("full_name"),
        roles=session.get("roles", []),
        dashboard=get_dashboard_data(),
        logout_csrf_token=session["logout_csrf_token"],
    )

