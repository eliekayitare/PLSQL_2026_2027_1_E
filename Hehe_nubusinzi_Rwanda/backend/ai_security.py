"""AI-only authentication that releases the main Oracle connection before RAG work."""

from functools import wraps
from flask import g, jsonify

from auth import authenticate_request, oracle_code
from database import main_connection


def require_ai_roles(*roles: str):
    def decorator(view):
        @wraps(view)
        def wrapped(*args, **kwargs):
            try:
                # Authentication is completed inside this context.  The pooled
                # HEHE_RW connection is closed before retrieval and Ollama work.
                with main_connection() as connection:
                    user = authenticate_request(connection)
                if user["role"] not in roles:
                    return jsonify({"error": "You are not authorized for the AI assistant."}), 403
                g.current_user = user
                return view(*args, **kwargs)
            except PermissionError:
                return jsonify({"error": "Authentication required."}), 401
            except Exception as error:
                if oracle_code(error) in {20002, 20003, -20002, -20003}:
                    return jsonify({"error": "Authentication required."}), 401
                return jsonify({"error": "Authentication service unavailable."}), 503
            finally:
                g.pop("current_user", None)
        return wrapped
    return decorator
