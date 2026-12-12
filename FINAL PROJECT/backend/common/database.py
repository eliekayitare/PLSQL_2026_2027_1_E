"""Oracle connection and shared request guards."""

from functools import wraps

import oracledb
from flask import abort, jsonify, redirect, request, session, url_for

from backend.common.settings import get_setting


def get_db_connection():
    missing_settings = [
        name
        for name in ("FINDBACK_DB_USER", "FINDBACK_DB_PASSWORD")
        if not get_setting(name)
    ]
    if missing_settings:
        raise RuntimeError(
            "Required Oracle connection settings are missing: "
            + ", ".join(missing_settings)
        )

    return oracledb.connect(
        user=get_setting("FINDBACK_DB_USER"),
        password=get_setting("FINDBACK_DB_PASSWORD"),
        dsn=get_setting(
            "FINDBACK_DB_DSN",
            "localhost:1521/XEPDB1",
        ),
    )


def login_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if not session.get("user_id"):
            if request.path.startswith("/api/") or request.path == "/ask":
                return jsonify({"error": "Please sign in."}), 401

            return redirect(url_for("auth.login"))

        return view(*args, **kwargs)

    return wrapped


def role_required(*allowed_roles):
    def decorator(view):
        @wraps(view)
        def wrapped(*args, **kwargs):
            if not session.get("user_id"):
                return redirect(url_for("auth.login"))

            user_roles = set(session.get("roles", []))

            if not user_roles.intersection(allowed_roles):
                abort(403)

            return view(*args, **kwargs)

        return wrapped

    return decorator
