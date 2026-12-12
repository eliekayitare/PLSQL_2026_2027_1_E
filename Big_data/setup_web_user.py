import getpass
import hashlib
import os
import secrets
import sys

import oracledb

from config import oracle_config


ITERATIONS = 310_000


def password_hash(password, salt):
    return hashlib.pbkdf2_hmac(
        "sha256", password.encode("utf-8"), bytes.fromhex(salt), ITERATIONS
    ).hex()


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python setup_web_user.py <existing-active-username>")

    username = sys.argv[1].strip()
    password = getpass.getpass("Set application password: ")
    confirm = getpass.getpass("Confirm application password: ")
    if len(password) < 12:
        raise SystemExit("Choose a password with at least 12 characters.")
    if password != confirm:
        raise SystemExit("Passwords did not match.")

    salt = secrets.token_hex(16)
    digest = password_hash(password, salt)
    cfg = oracle_config()
    with oracledb.connect(**cfg) as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                UPDATE users
                SET app_password_salt=:salt, app_password_hash=:digest
                WHERE UPPER(username)=UPPER(:username)
                  AND account_status='ACTIVE'
                """,
                {"salt": salt, "digest": digest, "username": username},
            )
            if cursor.rowcount != 1:
                raise RuntimeError("No matching active application user was updated.")
        connection.commit()
    print("Application password configured.")


if __name__ == "__main__":
    main()
