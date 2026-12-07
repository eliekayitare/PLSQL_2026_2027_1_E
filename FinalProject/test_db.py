import oracledb

try:
    connection = oracledb.connect(
        user="lecturer",
        password="Password123",
        dsn="127.0.0.1:1521/XEPDB1"
    )
    print("SUCCESS: Connected to Oracle!")
    connection.close()
except Exception as e:
    print(f"ERROR: Could not connect. Reason: {e}")