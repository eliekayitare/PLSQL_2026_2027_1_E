import oracledb


def get_connection(password):
    return oracledb.connect(
        user="GTAS_ADMIN",
        password=password,
        dsn="localhost:1521/XEPDB1"
    )


def get_total(query, password):
    with get_connection(password) as connection:
        with connection.cursor() as cursor:
            cursor.execute(query)
            return cursor.fetchone()[0]


def get_data(query, password, params=None):
    with get_connection(password) as connection:
        with connection.cursor() as cursor:
            cursor.execute(query, params or {})
            columns = [col[0] for col in cursor.description]
            rows = cursor.fetchall()
            return columns, rows
            
def generate_historical_alerts(password):
    with get_connection(password) as connection:
        with connection.cursor() as cursor:
            cursor.callproc(
                "PR_GENERATE_HISTORICAL_ALERTS"
            )
            connection.commit()