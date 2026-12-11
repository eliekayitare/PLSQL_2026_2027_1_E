from getpass import getpass
from database import get_connection
from auth import hash_password

users = [
    ("System Administrator",
     "admin", "ADMIN", None),

    ("Health Centre Data Clerk",
     "clerk", "DATA_CLERK", 9224),

    ("District Epidemiologist",
     "epidemiologist", "EPIDEMIOLOGIST", None)
]

with get_connection() as connection:
    with connection.cursor() as cursor:

        for name, username, role, facility in users:

            cursor.execute("""
                SELECT COUNT(*)
                FROM app_users
                WHERE LOWER(username) = LOWER(:username)
            """, username=username)

            if cursor.fetchone()[0] > 0:
                print(username, "already exists")
                continue

            while True:
                password = getpass(
                    f"Create password for {username}: "
                )

                if not 12 <= len(password.encode("utf-8")) <= 72:
                    print("Use a password of 12–72 bytes.")
                    continue

                confirm = getpass("Confirm password: ")

                if password == confirm:
                    break

                print("Passwords do not match.")

            cursor.execute("""
                INSERT INTO app_users (
                    role_id,
                    facility_id,
                    full_name,
                    username,
                    password_hash,
                    status,
                    created_at
                )
                VALUES (
                    (SELECT role_id FROM user_roles
                     WHERE role_name = :role),
                    :facility,
                    :full_name,
                    :username,
                    :password_hash,
                    'ACTIVE',
                    SYSTIMESTAMP
                )
            """, {
                "role": role,
                "facility": facility,
                "full_name": name,
                "username": username,
                "password_hash": hash_password(password)
            })

            print(username, "created successfully")

        connection.commit()

print("User account setup completed.")