import oracledb
from getpass import getpass

host = input("Oracle host [localhost]: ").strip() or "localhost"
password = getpass("Enter PHDS database password: ")

try:
    with oracledb.connect(
        user="phds",
        password=password,
        dsn=f"{host}:1521/XEPDB1"
    ) as connection:

        print("Oracle connection successful")

        with connection.cursor() as cursor:
            cursor.execute("SELECT COUNT(*) FROM user_tables")
            print("Total database tables:", cursor.fetchone()[0])

except oracledb.Error as error:
    print("Connection failed:", error)