from Backend.auth import (
    create_session,
    get_session_user,
    revoke_session
)

token = create_session(24)

try:
    print("Session created: PASS")

    user = get_session_user(token)

    assert user is not None
    assert user["user_id"] == 24
    assert user["role_code"] == "ANALYST"

    print("Session validation: PASS")
    print("Username:", user["username"])
    print("Role:", user["role_code"])

    assert get_session_user("invalid-token") is None
    print("Invalid token blocked: PASS")

finally:
    revoke_session(token)

assert get_session_user(token) is None

print("Session revocation: PASS")
print("ALL SESSION TESTS PASSED")