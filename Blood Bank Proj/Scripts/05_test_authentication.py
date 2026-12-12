from getpass import getpass
from Backend.auth import (
    authenticate_user,
    create_session,
    get_session_user,
    revoke_session
)

username = input("Username: ")
password = getpass("Password: ")

user = authenticate_user(username, password)

if user is None:
    print("Authentication failed.")

else:
    print("Authentication: PASS")
    print("Username:", user["username"])
    print("Role:", user["role_code"])

    token = create_session(user["user_id"])

    try:
        session_user = get_session_user(token)

        assert session_user is not None
        assert session_user["user_id"] == user["user_id"]

        print("Session validation: PASS")

    finally:
        revoke_session(token)

    assert get_session_user(token) is None

    print("Logout: PASS")
    print("ALL AUTHENTICATION TESTS PASSED")