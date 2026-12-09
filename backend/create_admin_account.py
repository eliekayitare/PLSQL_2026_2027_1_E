
from getpass import getpass
from pathlib import Path
import tempfile

from argon2 import PasswordHasher


def sql_literal(value: str) -> str:
    """Safely format a value as an Oracle SQL string literal."""
    return "'" + value.replace("'", "''") + "'"


def main() -> None:
    print("COMMODITY PROJECT - ADMINISTRATOR ACCOUNT SETUP")
    print("-" * 48)

    username = input("Administrator username: ").strip()
    full_name = input("Administrator full name: ").strip()
    email = input("Administrator email: ").strip()

    if not username or not full_name or not email:
        raise ValueError("Username, full name and email are required.")

    if len(username) > 80 or len(full_name) > 150 or len(email) > 150:
        raise ValueError("One or more fields exceed the database limits.")

    if "\n" in username + full_name + email or "\r" in username + full_name + email:
        raise ValueError("Newlines are not allowed in account details.")

    if "@" not in email:
        raise ValueError("Please enter a valid email address.")

    password = getpass("Create a unique project password (hidden): ")
    confirmation = getpass("Confirm project password (hidden): ")

    if password != confirmation:
        raise ValueError("The passwords do not match.")

    if len(password) < 12:
        raise ValueError("Use a project password with at least 12 characters.")

    # Argon2id generates a salted password hash.
    password_hash = PasswordHasher().hash(password)

    if not password_hash.startswith("$argon2id$"):
        raise RuntimeError("Unexpected password-hashing algorithm.")

    # Release references to the password as soon as possible.
    del password
    del confirmation

    sql = f"""
SET SERVEROUTPUT ON;

DECLARE
    v_user_id APP_USERS.USER_ID%TYPE;
    v_role_id ROLES.ROLE_ID%TYPE;
BEGIN
    SELECT ROLE_ID
    INTO v_role_id
    FROM ROLES
    WHERE ROLE_NAME = 'ADMINISTRATOR';

    INSERT INTO APP_USERS (
        USERNAME,
        EMAIL,
        PASSWORD_HASH,
        FULL_NAME,
        IS_ACTIVE,
        CREATED_AT
    )
    VALUES (
        {sql_literal(username)},
        {sql_literal(email)},
        {sql_literal(password_hash)},
        {sql_literal(full_name)},
        'Y',
        SYSTIMESTAMP
    )
    RETURNING USER_ID INTO v_user_id;

    INSERT INTO USER_ROLE_ASSIGNMENTS (
        USER_ID,
        ROLE_ID,
        ASSIGNED_AT,
        ASSIGNED_BY
    )
    VALUES (
        v_user_id,
        v_role_id,
        SYSTIMESTAMP,
        NULL
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Administrator account created. USER_ID=' || v_user_id
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

SELECT
    u.USER_ID,
    u.USERNAME,
    u.FULL_NAME,
    u.IS_ACTIVE,
    r.ROLE_NAME
FROM APP_USERS u
JOIN USER_ROLE_ASSIGNMENTS ura
    ON u.USER_ID = ura.USER_ID
JOIN ROLES r
    ON ura.ROLE_ID = r.ROLE_ID
WHERE u.USERNAME = {sql_literal(username)};
"""

    # Keep the generated SQL outside the Git project.
    output_path = (
        Path(tempfile.gettempdir())
        / "commodity_project_admin_setup_LOCAL.sql"
    )

    output_path.write_text(sql, encoding="utf-8")

    print("\nAdministrator setup SQL file generated.")
    print(f"Location: {output_path}")
    print("The password and hash were not printed.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, RuntimeError) as error:
        print(f"\nSetup stopped: {error}")