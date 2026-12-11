import bcrypt
from database import get_connection


def create_user(full_name, username, email,
                user_password, role_id, password):

    if len(user_password) < 12:
        raise ValueError("Use at least 12 characters.")

    password_hash = bcrypt.hashpw(
        user_password.encode(),
        bcrypt.gensalt()
    ).decode()

    with get_connection(password) as connection:
        with connection.cursor() as cursor:
            cursor.execute("""
                INSERT INTO users (
                    full_name,
                    username,
                    email,
                    password_hash,
                    role_id,
                    status,
                    created_at
                )
                VALUES (
                    :1, :2, :3, :4, :5,
                    'ACTIVE', SYSTIMESTAMP
                )
            """, [
                full_name,
                username,
                email,
                password_hash,
                role_id
            ])

        connection.commit()


def authenticate(username, user_password, password):

    with get_connection(password) as connection:
        with connection.cursor() as cursor:
            cursor.execute("""
                SELECT u.user_id,
                       u.full_name,
                       u.username,
                       u.password_hash,
                       r.role_name
                FROM users u
                JOIN roles r
                    ON u.role_id = r.role_id
                WHERE u.username = :1
                AND u.status = 'ACTIVE'
            """, [username])

            user = cursor.fetchone()

    if user and bcrypt.checkpw(
        user_password.encode(),
        user[3].encode()
    ):
        return {
            "user_id": user[0],
            "full_name": user[1],
            "username": user[2],
            "role": user[4]
        }

    return None