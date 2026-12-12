import oracledb
from getpass import getpass
from argon2 import PasswordHasher

ph = PasswordHasher()

db_password = getpass("Enter Oracle database password: ")

connection = oracledb.connect(
    user="BLOOD_BANK_PROJ",
    password=db_password,
    dsn="localhost:1521/XEPDB1"
)

cursor = connection.cursor()

try:
    cursor.execute("""
        SELECT USER_ID, USERNAME, ROLE_CODE
        FROM APP_USERS
        WHERE ACCOUNT_STATUS = 'ACTIVE'
          AND PASSWORD_HASH IS NULL
        ORDER BY USER_ID
    """)

    users = cursor.fetchall()

    for user_id, username, role in users:

        print(f"\nUsername: {username}")
        print(f"Role: {role}")

        while True:
            password = getpass("Create password: ")
            confirm = getpass("Confirm password: ")

            if len(password) < 12:
                print("Use at least 12 characters.")
                continue

            if password != confirm:
                print("Passwords do not match.")
                continue

            break

        password_hash = ph.hash(password)

        cursor.execute("""
            UPDATE APP_USERS
            SET PASSWORD_HASH = :password_hash,
                FAILED_LOGIN_ATTEMPTS = 0,
                LOCKED_UNTIL = NULL
            WHERE USER_ID = :user_id
              AND PASSWORD_HASH IS NULL
        """, {
            "password_hash": password_hash,
            "user_id": user_id
        })

        print("Password hash prepared successfully.")

    connection.commit()

    print("\nPASSWORD SETUP COMPLETED")

except Exception:
    connection.rollback()
    raise

finally:
    cursor.close()
    connection.close()