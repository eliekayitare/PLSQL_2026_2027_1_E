import bcrypt
from database import get_connection


def hash_password(password):
    return bcrypt.hashpw(
        password.encode("utf-8"),
        bcrypt.gensalt()
    ).decode("utf-8")


def authenticate(username, password):
    sql = """
        SELECT
            u.user_id,
            u.full_name,
            u.username,
            u.password_hash,
            r.role_name,
            u.facility_id
        FROM app_users u
        JOIN user_roles r
            ON u.role_id = r.role_id
        WHERE LOWER(u.username) = LOWER(:username)
          AND u.status = 'ACTIVE'
    """

    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                sql,
                username=username.strip()
            )
            user = cursor.fetchone()

    if user is None:
        return None

    try:
        valid = bcrypt.checkpw(
            password.encode("utf-8"),
            user[3].encode("utf-8")
        )
    except ValueError:
        return None

    if not valid:
        return None

    return {
        "user_id": user[0],
        "full_name": user[1],
        "username": user[2],
        "role": user[4],
        "facility_id": user[5]
    }