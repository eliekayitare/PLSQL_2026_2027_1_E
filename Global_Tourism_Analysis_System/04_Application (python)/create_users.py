from auth import create_user
from getpass import getpass

password = getpass("Enter Oracle password: ")

accounts = [
    ("System Administrator", "admin",
     "admin@example.com", 1),

    ("Tourism Officer", "officer",
     "officer@example.com", 2),

    ("Tourism Analyst", "analyst",
     "analyst@example.com", 3)
]

for name, username, email, role_id in accounts:

    user_password = getpass(
        f"Create password for {username}: "
    )

    create_user(
        name, username, email,
        user_password, role_id, password
    )

    print(f"{username} created successfully.")