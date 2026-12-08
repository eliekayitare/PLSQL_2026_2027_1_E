
from database import get_connection

connection = get_connection()

if connection:
    cursor = connection.cursor()

    cursor.execute("""
        SELECT COUNT(*)
        FROM APPOINTMENTS
    """)

    result = cursor.fetchone()

    print("Total appointments:", result[0])

    cursor.close()
    connection.close()
