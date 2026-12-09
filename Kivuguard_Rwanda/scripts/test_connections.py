import oracledb
from getpass import getpass

password = getpass("Enter KivuGuard database password: ")

try:
    with oracledb.connect(
        user="kivuguard",
        password=password,
        dsn="localhost:1521/XEPDB1"
    ) as connection:

        with connection.cursor() as cursor:

            cursor.execute("SELECT USER FROM dual")
            username = cursor.fetchone()[0]

            cursor.execute("SELECT COUNT(*) FROM user_tables")
            total_tables = cursor.fetchone()[0]

            print("=" * 45)
            print("KIVUGUARD RWANDA")
            print("Oracle connection successful")
            print(f"Connected user: {username}")
            print(f"Total tables: {total_tables}")
            print("=" * 45)

except oracledb.Error as error:
    print("Database connection failed")
    print(error)
