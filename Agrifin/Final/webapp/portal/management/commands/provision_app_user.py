from getpass import getpass

import oracledb
from django.contrib.auth.hashers import make_password
from django.core.management.base import BaseCommand, CommandError

from portal import db


class Command(BaseCommand):
    help = (
        "Provision an AgriFin application login from a trusted local "
        "administrator session."
    )

    def add_arguments(self, parser):
        parser.add_argument("--username", required=True)
        parser.add_argument(
            "--role",
            required=True,
            choices=("FARMER", "MARKET_OFFICER", "SYSTEM_ADMIN"),
        )
        parser.add_argument("--farmer-id", type=int)

    def handle(self, *args, **options):
        username = options["username"].strip()
        role_name = options["role"]
        farmer_id = options["farmer_id"]

        if not username or len(username) > 100:
            raise CommandError("Username must contain 1 to 100 characters.")
        if role_name == "FARMER" and farmer_id is None:
            raise CommandError("A FARMER login requires --farmer-id.")
        if role_name != "FARMER" and farmer_id is not None:
            raise CommandError("--farmer-id is only valid for a FARMER login.")

        password = getpass("Choose a website password (input is hidden): ")
        confirmation = getpass("Confirm website password: ")
        if len(password) < 12:
            raise CommandError("Choose a password with at least 12 characters.")
        if password != confirmation:
            raise CommandError("The password entries do not match.")

        password_hash = make_password(password)
        del password
        del confirmation

        try:
            with db.oracle_connection() as connection:
                try:
                    with connection.cursor() as cursor:
                        cursor.execute(
                            """
                            SELECT app_user_id
                            FROM app_users
                            WHERE UPPER(username) = UPPER(:username)
                            """,
                            {"username": username},
                        )
                        if cursor.fetchone() is not None:
                            raise CommandError(
                                "That application username already exists."
                            )

                        cursor.execute(
                            """
                            SELECT role_id
                            FROM app_roles
                            WHERE role_name = :role_name
                            """,
                            {"role_name": role_name},
                        )
                        role_row = cursor.fetchone()
                        if role_row is None:
                            raise CommandError(
                                f"Role {role_name} is not seeded in APP_ROLES."
                            )
                        role_id = role_row[0]

                        if farmer_id is not None:
                            cursor.execute(
                                """
                                SELECT status
                                FROM farmers
                                WHERE farmer_id = :farmer_id
                                """,
                                {"farmer_id": farmer_id},
                            )
                            farmer_row = cursor.fetchone()
                            if farmer_row is None:
                                raise CommandError(
                                    f"Farmer {farmer_id} does not exist."
                                )
                            if farmer_row[0] != "ACTIVE":
                                raise CommandError(
                                    f"Farmer {farmer_id} is not ACTIVE."
                                )

                            cursor.execute(
                                """
                                SELECT app_user_id
                                FROM app_users
                                WHERE farmer_id = :farmer_id
                                """,
                                {"farmer_id": farmer_id},
                            )
                            if cursor.fetchone() is not None:
                                raise CommandError(
                                    f"Farmer {farmer_id} already has an app login."
                                )

                        cursor.execute(
                            """
                            INSERT INTO app_users (username, password_hash, farmer_id)
                            VALUES (:username, :password_hash, :farmer_id)
                            """,
                            {
                                "username": username,
                                "password_hash": password_hash,
                                "farmer_id": farmer_id,
                            },
                        )
                        cursor.execute(
                            """
                            SELECT app_user_id
                            FROM app_users
                            WHERE UPPER(username) = UPPER(:username)
                            """,
                            {"username": username},
                        )
                        app_user_id = cursor.fetchone()[0]
                        cursor.execute(
                            """
                            INSERT INTO app_user_roles (app_user_id, role_id, is_active)
                            VALUES (:app_user_id, :role_id, 'Y')
                            """,
                            {"app_user_id": app_user_id, "role_id": role_id},
                        )
                    connection.commit()
                except CommandError:
                    connection.rollback()
                    raise
                except oracledb.DatabaseError as error:
                    connection.rollback()
                    raise CommandError(
                        "Oracle rejected account provisioning. Confirm this is a "
                        "trusted provisioning connection and that the AgriFin "
                        f"schema objects are available. Oracle reported: {error}"
                    ) from error
        except db.OracleConfigurationError as error:
            raise CommandError(f"Oracle settings are incomplete: {error}") from error
        except oracledb.DatabaseError as error:
            raise CommandError(
                f"Could not connect to Oracle for account provisioning: {error}"
            ) from error

        self.stdout.write(
            self.style.SUCCESS(
                f"Created {role_name} application login '{username}' "
                f"(APP_USER_ID {app_user_id})."
            )
        )
