"""
CommodityIQ Authentication Tests
=================================
Tests 1–12 from the specification.

All Oracle database calls are mocked.
No real database connection is required.
No test accounts are inserted into the real database.
"""

import os
import sys
import unittest
from unittest.mock import patch, MagicMock

# Ensure the project root is on the path.
sys.path.insert(
    0,
    os.path.join(os.path.dirname(__file__), "..", "..")
)

# Set required environment variables before importing app modules.
os.environ.setdefault("FLASK_SECRET_KEY", "test-secret-key-for-unit-tests")
os.environ.setdefault("APP_DB_USER", "COMMODITY_APP")
os.environ.setdefault("APP_DB_PASSWORD", "test-password")
os.environ.setdefault("APP_DB_DSN", "localhost:1521/testdb")
os.environ.setdefault("ORACLE_USER", "AI_READONLY")
os.environ.setdefault("ORACLE_PASSWORD", "test-password")
os.environ.setdefault("ORACLE_DSN", "localhost:1521/testdb")

from argon2 import PasswordHasher

# Pre-compute a valid Argon2id hash for "correct-password".
_ph = PasswordHasher()
VALID_HASH = _ph.hash("correct-password")


# ============================================================
# HELPERS
# ============================================================

def _mock_auth_conn(
    user_row=None,
    permission_raises=None,
):
    """
    Return a context-manager mock for _get_auth_connection().

    user_row: tuple returned by cursor.fetchone() for the user lookup.
    permission_raises: if set, callproc raises this exception.
    """
    conn = MagicMock()
    cursor = MagicMock()

    conn.__enter__ = MagicMock(return_value=conn)
    conn.__exit__ = MagicMock(return_value=False)
    cursor.__enter__ = MagicMock(return_value=cursor)
    cursor.__exit__ = MagicMock(return_value=False)

    conn.cursor.return_value = cursor
    cursor.fetchone.return_value = user_row

    if permission_raises:
        cursor.callproc.side_effect = permission_raises
    else:
        cursor.callproc.return_value = None

    return conn


# ============================================================
# AUTH SERVICE TESTS
# ============================================================

class TestAuthService(unittest.TestCase):

    def _call(self, username, password, user_row=None, perm_raises=None):
        from backend.auth_service import authenticate_user

        conn = _mock_auth_conn(user_row=user_row, permission_raises=perm_raises)

        with patch("backend.auth_service._get_auth_connection", return_value=conn):
            return authenticate_user(username, password)

    # Test 1: Correct username and password.
    def test_01_correct_credentials(self):
        row = (1, "admin", "Admin User", VALID_HASH, "Y")
        result = self._call("admin", "correct-password", user_row=row)
        self.assertIsNotNone(result)
        self.assertEqual(result["username"], "admin")
        self.assertEqual(result["full_name"], "Admin User")
        self.assertEqual(result["user_id"], 1)

    # Test 2: Incorrect password.
    def test_02_wrong_password(self):
        row = (1, "admin", "Admin User", VALID_HASH, "Y")
        result = self._call("admin", "wrong-password", user_row=row)
        self.assertIsNone(result)

    # Test 3: Unknown username.
    def test_03_unknown_username(self):
        result = self._call("nobody", "any-password", user_row=None)
        self.assertIsNone(result)

    # Test 4: Inactive user.
    def test_04_inactive_user(self):
        row = (2, "inactive_user", "Inactive", VALID_HASH, "N")
        result = self._call("inactive_user", "correct-password", user_row=row)
        self.assertIsNone(result)

    # Test 5: Active user without VIEW_PRICE_DATA.
    def test_05_no_view_price_data_permission(self):
        import oracledb

        row = (3, "noperm", "No Perm User", VALID_HASH, "Y")

        # Simulate ORA-20003 permission denied from SECURITY_PKG.
        db_error = oracledb.DatabaseError()
        error_obj = MagicMock()
        error_obj.code = 20003
        db_error.args = (error_obj,)

        result = self._call(
            "noperm", "correct-password",
            user_row=row,
            perm_raises=db_error,
        )
        self.assertIsNone(result)

    # Test 6: Active administrator with VIEW_PRICE_DATA.
    def test_06_administrator_with_permission(self):
        row = (4, "sysadmin", "System Administrator", VALID_HASH, "Y")
        result = self._call("sysadmin", "correct-password", user_row=row)
        self.assertIsNotNone(result)
        self.assertEqual(result["username"], "sysadmin")

    # Test: login SELECT targets the restricted view, not the base table.
    def test_login_query_uses_restricted_view(self):
        import inspect
        from backend import auth_service
        source = inspect.getsource(auth_service.authenticate_user)
        self.assertIn("vw_commodity_app_login", source)
        self.assertNotIn(
            "FROM commodity_project.app_users",
            source,
            "authenticate_user must not SELECT directly from app_users",
        )

    # Test: LAST_LOGIN_AT update still targets the base table.
    def test_last_login_update_targets_base_table(self):
        import inspect
        from backend import auth_service
        source = inspect.getsource(auth_service._update_last_login)
        self.assertIn("commodity_project.app_users", source)


        from backend.auth_service import authenticate_user
        self.assertIsNone(authenticate_user("", "password"))
        self.assertIsNone(authenticate_user("user", ""))


# ============================================================
# FLASK ROUTE TESTS
# ============================================================

class TestFlaskRoutes(unittest.TestCase):

    def setUp(self):
        from backend.app import app
        app.config["TESTING"] = True
        app.config["SESSION_COOKIE_SECURE"] = False
        self.client = app.test_client()

    # Test 7: Successful logout.
    def test_07_logout_clears_session(self):
        with self.client.session_transaction() as sess:
            sess["user_id"] = 1
            sess["username"] = "admin"
            sess["full_name"] = "Admin User"

        response = self.client.post("/logout")
        self.assertEqual(response.status_code, 200)

        with self.client.session_transaction() as sess:
            self.assertNotIn("user_id", sess)

    # Test 8: Unauthenticated access to dashboard redirects to /login.
    def test_08_unauthenticated_dashboard_redirect(self):
        response = self.client.get("/")
        self.assertEqual(response.status_code, 302)
        self.assertIn("/login", response.headers["Location"])

    # Test 9: Unauthenticated API returns 401 JSON.
    def test_09_unauthenticated_api_returns_401(self):
        response = self.client.get("/api/dashboard")
        self.assertEqual(response.status_code, 401)
        data = response.get_json()
        self.assertFalse(data["success"])

    # Test 10: Authenticated access to dashboard.
    def test_10_authenticated_dashboard(self):
        with self.client.session_transaction() as sess:
            sess["user_id"] = 1
            sess["username"] = "admin"
            sess["full_name"] = "Admin User"

        with patch("backend.app.get_market_summaries", return_value=[]), \
             patch("backend.app.get_forecasts", return_value=[]), \
             patch("backend.app.get_alerts", return_value=[]), \
             patch("backend.app.get_observations", return_value=[]):

            response = self.client.get("/api/dashboard")
            self.assertEqual(response.status_code, 200)
            data = response.get_json()
            self.assertTrue(data["success"])

    # Test 11: Authenticated access to AI Assistant API.
    def test_11_authenticated_assistant(self):
        with self.client.session_transaction() as sess:
            sess["user_id"] = 1
            sess["username"] = "admin"
            sess["full_name"] = "Admin User"

        mock_result = {
            "success": True,
            "answer": "Test answer.",
            "source": "test",
        }

        with patch("backend.app.answer_question", return_value=mock_result):
            response = self.client.post(
                "/api/assistant/ask",
                json={"question": "What is the rice price?"},
            )
            self.assertEqual(response.status_code, 200)
            data = response.get_json()
            self.assertTrue(data["success"])

    # Test 12: Expired session — API returns 401.
    def test_12_expired_session_api_returns_401(self):
        # No session set — simulates expired/missing session.
        response = self.client.get("/api/markets")
        self.assertEqual(response.status_code, 401)
        data = response.get_json()
        self.assertFalse(data["success"])

    # Additional: /login GET returns 200 when not authenticated.
    def test_login_page_accessible(self):
        response = self.client.get("/login")
        self.assertEqual(response.status_code, 200)

    # Additional: /api/health is public.
    def test_health_is_public(self):
        response = self.client.get("/api/health")
        self.assertIn(response.status_code, (200, 503))

    # Additional: assistant.html is protected.
    def test_assistant_html_protected(self):
        response = self.client.get("/assets/assistant.html")
        self.assertEqual(response.status_code, 302)
        self.assertIn("/login", response.headers["Location"])

    # Additional: POST /login with correct credentials sets session.
    def test_login_post_sets_session(self):
        mock_user = {
            "user_id": 1,
            "username": "admin",
            "full_name": "Admin User",
        }

        with patch("backend.app.authenticate_user", return_value=mock_user):
            response = self.client.post(
                "/login",
                json={"username": "admin", "password": "correct-password"},
            )
            self.assertEqual(response.status_code, 200)
            data = response.get_json()
            self.assertTrue(data["success"])

        with self.client.session_transaction() as sess:
            self.assertEqual(sess.get("user_id"), 1)
            self.assertEqual(sess.get("username"), "admin")

    # Additional: POST /login with wrong credentials returns 401.
    def test_login_post_wrong_credentials(self):
        with patch("backend.app.authenticate_user", return_value=None):
            response = self.client.post(
                "/login",
                json={"username": "admin", "password": "wrong"},
            )
            self.assertEqual(response.status_code, 401)
            data = response.get_json()
            self.assertFalse(data["success"])


# ============================================================
# OPEN-REDIRECT SAFETY TEST
# ============================================================

class TestSafeRedirect(unittest.TestCase):

    def test_safe_redirect_allows_relative(self):
        from backend.app import _safe_redirect
        self.assertEqual(_safe_redirect("/dashboard"), "/dashboard")

    def test_safe_redirect_blocks_external(self):
        from backend.app import _safe_redirect
        self.assertEqual(_safe_redirect("https://evil.com"), "/")

    def test_safe_redirect_blocks_protocol_relative(self):
        from backend.app import _safe_redirect
        self.assertEqual(_safe_redirect("//evil.com"), "/")

    def test_safe_redirect_empty_returns_root(self):
        from backend.app import _safe_redirect
        self.assertEqual(_safe_redirect(""), "/")


if __name__ == "__main__":
    unittest.main(verbosity=2)
