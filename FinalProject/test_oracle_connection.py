import oracledb
import getpass

# Initialize Oracle Instant Client
oracledb.init_oracle_client(
    lib_dir="/opt/oracle/instantclient_23_26"
)

# Get database credentials securely
username = input("Oracle username: ")
password = getpass.getpass("Oracle password: ")

try:
    connection = oracledb.connect(
        user=username,
        password=password,
        dsn="localhost:1521/XEPDB1"
    )

    cursor = connection.cursor()

    cursor.execute("""
        SELECT
            SYS_CONTEXT('USERENV', 'SERVICE_NAME'),
            USER
        FROM DUAL
    """)

    result = cursor.fetchone()

    print("\nSUCCESS! Python is connected to Oracle Database.")
    print("Service:", result[0])
    print("Database user:", result[1])

    cursor.close()
    connection.close()

except oracledb.Error as error:
    print("\nOracle connection failed:")
    print(error)