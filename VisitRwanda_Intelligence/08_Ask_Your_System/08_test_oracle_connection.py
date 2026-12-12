
import getpass
import oracledb

# Oracle database connection settings
DB_USER = "VR_INTELLIGENCE"
DB_HOST = "localhost"
DB_PORT = 1521
DB_SERVICE = "XEPDB1"

# Ask for the password securely (it will not be saved)
password = getpass.getpass("Enter your Oracle password: ")

connection = None

try:
    connection = oracledb.connect(
        user=DB_USER,
        password=password,
        dsn=f"{DB_HOST}:{DB_PORT}/{DB_SERVICE}"
    )

    print("\nSuccessfully connected to Oracle!")

    cursor = connection.cursor()

    # Test access to an approved AI view
    cursor.execute("""
        SELECT COUNT(*)
        FROM AI_VISITOR_STATISTICS_V
    """)

    row_count = cursor.fetchone()[0]

    print("AI visitor statistics view is accessible.")
    print("Available records:", row_count)

    cursor.close()

except oracledb.Error as error:
    print("\nOracle connection failed.")
    print("Error:", error)

finally:
    if connection is not None:
        connection.close()
        print("Database connection closed.")
