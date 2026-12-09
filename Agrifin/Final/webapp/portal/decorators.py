import logging
from functools import wraps

import oracledb
from django.contrib import messages
from django.shortcuts import redirect, render

from . import auth, db

logger = logging.getLogger(__name__)


def application_login_required(view):
    @wraps(view)
    def wrapped(request, *args, **kwargs):
        token = request.session.get("app_token")
        if not token:
            return redirect("login")

        try:
            with db.authenticated_connection(token) as connection:
                principal = auth.load_current_principal(connection)
                if principal is None:
                    request.session.flush()
                    messages.warning(request, "Your session has ended. Please sign in again.")
                    return redirect("login")
                request.principal = principal
                request.oracle_connection = connection
                return view(request, *args, **kwargs)
        except db.OracleConfigurationError:
            logger.exception("AgriFin Oracle settings are unavailable.")
            return render(request, "portal/service_unavailable.html", status=503)
        except oracledb.DatabaseError as error:
            if db.oracle_error_code(error) == 20009:
                request.session.flush()
                messages.warning(request, "Your session has expired. Please sign in again.")
                return redirect("login")
            logger.exception("Oracle operation failed while serving an authenticated request.")
            return render(request, "portal/service_unavailable.html", status=503)

    return wrapped
