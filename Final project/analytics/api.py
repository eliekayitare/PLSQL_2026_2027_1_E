
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from database import get_connection
from prediction import generate_appointment_forecast


app = FastAPI(title="DQMS Analytics API")

# Allow requests from the React frontend
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
def home():
    return {
        "message": "DQMS Analytics API is running successfully"
    }


@app.get("/api/analytics/appointments")
def appointment_analytics():
    connection = get_connection()

    if connection is None:
        return {"error": "Database connection failed"}

    try:
        cursor = connection.cursor()

        cursor.execute("""
            SELECT APPOINTMENT_STATUS, COUNT(*)
            FROM APPOINTMENTS
            GROUP BY APPOINTMENT_STATUS
            ORDER BY APPOINTMENT_STATUS
        """)

        status_data = [
            {"status": row[0], "total": row[1]}
            for row in cursor.fetchall()
        ]

        cursor.execute("""
            SELECT D.DEPARTMENT_NAME, COUNT(*)
            FROM APPOINTMENTS A
            JOIN DEPARTMENTS D
                ON A.DEPARTMENT_ID = D.DEPARTMENT_ID
            GROUP BY D.DEPARTMENT_NAME
            ORDER BY COUNT(*) DESC
        """)

        department_data = [
            {"department": row[0], "total": row[1]}
            for row in cursor.fetchall()
        ]

        return {
            "status": "success",
            "appointment_status": status_data,
            "department_distribution": department_data
        }

    except Exception as error:
        return {"error": str(error)}

    finally:
        connection.close()



@app.get("/api/analytics/queue")
def queue_analytics():
    connection = get_connection()

    if connection is None:
        return {"error": "Database connection failed"}

    try:
        cursor = connection.cursor()

        cursor.execute("""
            WITH LIVE_QUEUES AS (
                SELECT DISTINCT QUEUE_ID
                FROM QUEUE_HISTORY
                WHERE ACTION_TYPE = 'SERVICE_STARTED'
            ),
            QUEUE_EVENTS AS (
                SELECT
                    H.QUEUE_ID,
                    MIN(CASE
                        WHEN H.ACTION_TYPE = 'SERVICE_STARTED'
                        THEN H.ACTION_TIME
                    END) AS SERVICE_START_TIME,
                    MIN(CASE
                        WHEN H.ACTION_TYPE = 'SERVICE_COMPLETED'
                        THEN H.ACTION_TIME
                    END) AS SERVICE_END_TIME
                FROM QUEUE_HISTORY H
                JOIN LIVE_QUEUES L
                    ON L.QUEUE_ID = H.QUEUE_ID
                GROUP BY H.QUEUE_ID
            )
            SELECT
                Q.QUEUE_ID,
                Q.QUEUE_NUMBER,
                Q.QUEUE_STATUS,
                Q.CHECK_IN_TIME,
                Q.CALLED_TIME,
                E.SERVICE_START_TIME,
                E.SERVICE_END_TIME
            FROM QUEUE_TICKETS Q
            JOIN QUEUE_EVENTS E
                ON E.QUEUE_ID = Q.QUEUE_ID
            ORDER BY Q.QUEUE_ID
        """)

        rows = cursor.fetchall()

        queues = []

        for row in rows:
            queue_id, number, status, check_in, called, start, end = row

            waiting = None
            service = None

            if called and check_in:
                waiting = round(
                    (called - check_in).total_seconds() / 60, 2
                )

            if start and end:
                service = round(
                    (end - start).total_seconds() / 60, 2
                )

            queues.append({
                "queue_id": queue_id,
                "queue_number": number,
                "queue_status": status,
                "waiting_minutes": waiting,
                "service_minutes": service
            })

        waiting_values = [
            q["waiting_minutes"]
            for q in queues
            if q["waiting_minutes"] is not None
            and q["waiting_minutes"] >= 0
        ]

        service_values = [
            q["service_minutes"]
            for q in queues
            if q["service_minutes"] is not None
            and q["service_minutes"] >= 0
        ]

        def calculate_summary(values):
            if not values:
                return {
                    "count": 0,
                    "average": 0,
                    "maximum": 0,
                    "minimum": 0
                }

            return {
                "count": len(values),
                "average": round(sum(values) / len(values), 2),
                "maximum": round(max(values), 2),
                "minimum": round(min(values), 2)
            }

        return {
            "status": "success",
            "total_queues": len(queues),
            "waiting_time": calculate_summary(waiting_values),
            "service_duration": calculate_summary(service_values),
            "queues": queues
        }

    except Exception as error:
        return {"error": str(error)}

    finally:
        connection.close()


@app.get("/api/analytics/monthly")
def monthly_analytics():
    connection = get_connection()

    if connection is None:
        return {"error": "Database connection failed"}

    try:
        cursor = connection.cursor()

        cursor.execute("""
            SELECT
                TO_CHAR(
                    TRUNC(APPOINTMENT_DATE, 'MM'),
                    'YYYY-MM'
                ) AS APPOINTMENT_MONTH,
                COUNT(*) AS TOTAL
            FROM APPOINTMENTS
            GROUP BY TRUNC(APPOINTMENT_DATE, 'MM')
            ORDER BY TRUNC(APPOINTMENT_DATE, 'MM')
        """)

        monthly_data = [
            {
                "month": row[0],
                "total": row[1]
            }
            for row in cursor.fetchall()
        ]

        return {
            "status": "success",
            "monthly_trends": monthly_data
        }

    except Exception as error:
        return {"error": str(error)}

    finally:
        connection.close()


@app.get("/api/analytics/distribution")
def appointment_distribution():
    connection = get_connection()

    if connection is None:
        return {"error": "Database connection failed"}

    try:
        cursor = connection.cursor()

        # Appointments by weekday
        cursor.execute("""
            SELECT
                TO_CHAR(
                    APPOINTMENT_DATE,
                    'FMDay',
                    'NLS_DATE_LANGUAGE=ENGLISH'
                ) AS WEEKDAY,
                COUNT(*) AS TOTAL
            FROM APPOINTMENTS
            GROUP BY
                TO_CHAR(
                    APPOINTMENT_DATE,
                    'FMDay',
                    'NLS_DATE_LANGUAGE=ENGLISH'
                ),
                TO_CHAR(APPOINTMENT_DATE, 'D')
            ORDER BY
                MIN(
                    TRUNC(APPOINTMENT_DATE)
                    - TRUNC(APPOINTMENT_DATE, 'IW')
                )
        """)

        weekday_data = [
            {
                "weekday": row[0].strip(),
                "total": row[1]
            }
            for row in cursor.fetchall()
        ]

        # Appointments by hour
        cursor.execute("""
            SELECT
                TO_NUMBER(
                    TO_CHAR(APPOINTMENT_DATE, 'HH24')
                ) AS APPOINTMENT_HOUR,
                COUNT(*) AS TOTAL
            FROM APPOINTMENTS
            GROUP BY TO_CHAR(APPOINTMENT_DATE, 'HH24')
            ORDER BY TO_CHAR(APPOINTMENT_DATE, 'HH24')
        """)

        hourly_data = [
            {
                "hour": row[0],
                "total": row[1]
            }
            for row in cursor.fetchall()
        ]

        return {
            "status": "success",
            "weekday_distribution": weekday_data,
            "hourly_distribution": hourly_data
        }

    except Exception as error:
        return {"error": str(error)}

    finally:
        connection.close()

@app.get("/api/predictions/appointments")
def predict_appointments():
    try:
        result = generate_appointment_forecast(forecast_days=7)
        return result

    except Exception as error:
        raise HTTPException(
            status_code=500,
            detail=str(error)
        )