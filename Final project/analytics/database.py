
import oracledb

# Oracle DQMS database configuration
DB_USER = "DQMS"
DB_PASSWORD = "auca2025"
DB_DSN = "localhost:1521/XEPDB1"


def get_connection():
    try:
        connection = oracledb.connect(
            user=DB_USER,
            password=DB_PASSWORD,
            dsn=DB_DSN
        )

        print("Successfully connected to DQMS Oracle Database!")
        return connection

    except oracledb.Error as error:
        print("Database connection failed:", error)
        return None
