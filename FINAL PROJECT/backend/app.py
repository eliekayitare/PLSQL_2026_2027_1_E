"""Flask application factory and blueprint registration."""

import os
from pathlib import Path

from flask import Flask

from backend.common.settings import get_setting


def create_app():
    project_root = Path(__file__).resolve().parent.parent
    frontend_root = project_root / "frontend"
    app = Flask(
        __name__,
        template_folder=str(frontend_root / "templates"),
        static_folder=str(frontend_root / "static"),
    )
    app.config["SECRET_KEY"] = get_setting("FINDBACK_SESSION_SECRET")
    app.config["SESSION_COOKIE_HTTPONLY"] = True
    app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
    app.config["SESSION_COOKIE_SECURE"] = os.environ.get("FINDBACK_HTTPS", "0") == "1"

    if not app.config["SECRET_KEY"]:
        raise RuntimeError(
            "FINDBACK_SESSION_SECRET is missing. Configure it in PowerShell or Windows Credential Manager."
        )

    from backend.website.authentication import bp as authentication_blueprint
    from backend.website.dashboard import bp as dashboard_blueprint
    from backend.analysis.reports import bp as reports_blueprint
    from backend.ai_assistant.assistant import bp as assistant_blueprint

    app.register_blueprint(authentication_blueprint)
    app.register_blueprint(dashboard_blueprint)
    app.register_blueprint(reports_blueprint)
    app.register_blueprint(assistant_blueprint)
    return app
