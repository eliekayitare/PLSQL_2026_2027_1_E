
import os
import getpass
import oracledb
from dotenv import load_dotenv
from argon2 import PasswordHasher

load_dotenv()

username = "nta_admin"

password = getpass.getpass("Enter your new administrator password: ")
confirmation = getpass.getpass("Confirm your new password: ")

if len(password) < 12:
    raise SystemExit("Password must contain at least 12 characters.")

if password != confirmation:
    raise SystemExit("Passwords do not match. Nothing was changed.")

hasher = PasswordHasher()
password_hash = hasher.hash(password)

dsn = (
    f"{os.getenv('DATABASE_HOST')}:"
    f"{os.getenv('DATABASE_PORT')}/"
    f"{os.getenv('DATABASE_SERVICE')}"
)

connection = oracledb.connect(
    user=os.getenv("DATABASE_USER"),
    password=os.getenv("DATABASE_PASSWORD"),
    dsn=dsn
)

try:
    cursor = connection.cursor()

    cursor.execute("""
        SELECT u.USER_ID, u.ACCOUNT_STATUS
        FROM APP_USERS u
        JOIN USER_ROLES ur ON ur.USER_ID = u.USER_ID
        JOIN ROLES r ON r.ROLE_ID = ur.ROLE_ID
        WHERE u.USERNAME = :username
          AND r.ROLE_NAME = 'SYSTEM_ADMINISTRATOR'
        FOR UPDATE
    """, username=username)

    account = cursor.fetchone()

    if account is None:
        raise RuntimeError("Administrator account was not found.")

    if account[1] != "ACTIVE":
        raise RuntimeError("Administrator account is not active.")

    cursor.execute("""
        UPDATE APP_USERS
        SET PASSWORD_HASH = :password_hash
        WHERE USER_ID = :user_id
    """, password_hash=password_hash, user_id=account[0])

    if cursor.rowcount != 1:
        raise RuntimeError("Password update failed.")

    connection.commit()

    print("Administrator password successfully reset.")
    print("Username: nta_admin")
    print("Administrator role and account status were preserved.")

except Exception:
    connection.rollback()
    raise

finally:
    connection.close()
