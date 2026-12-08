import pandas as pd
import matplotlib.pyplot as plt
import os
from database import get_connection

CHARTS_DIR = "charts"
os.makedirs(CHARTS_DIR, exist_ok=True)

QUERY = """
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
"""

def analyze_queue_performance():
    connection = get_connection()

    if connection is None:
        return

    try:
        df = pd.read_sql(QUERY, connection)

        # Convert timestamp columns
        timestamp_columns = [
            "CHECK_IN_TIME",
            "CALLED_TIME",
            "SERVICE_START_TIME",
            "SERVICE_END_TIME"
        ]

        for column in timestamp_columns:
            df[column] = pd.to_datetime(df[column])

        # Calculate waiting time in minutes
        df["WAITING_MINUTES"] = (
            df["CALLED_TIME"] - df["CHECK_IN_TIME"]
        ).dt.total_seconds() / 60

        # Calculate service duration in minutes
        df["SERVICE_MINUTES"] = (
            df["SERVICE_END_TIME"] - df["SERVICE_START_TIME"]
        ).dt.total_seconds() / 60

        # Keep only valid, non-negative durations
        valid_waiting = df.loc[
            df["WAITING_MINUTES"].notna()
            & (df["WAITING_MINUTES"] >= 0),
            "WAITING_MINUTES"
        ]

        valid_service = df.loc[
            df["SERVICE_MINUTES"].notna()
            & (df["SERVICE_MINUTES"] >= 0),
            "SERVICE_MINUTES"
        ]

        print("\n========== DQMS QUEUE PERFORMANCE ==========")

        print("\nQueue records:")
        print(df[
            ["QUEUE_ID", "QUEUE_NUMBER", "QUEUE_STATUS",
             "WAITING_MINUTES", "SERVICE_MINUTES"]
        ].to_string(index=False))

        print("\nWaiting time analysis:")
        print("Queues with valid waiting times:", len(valid_waiting))

        if not valid_waiting.empty:
            print("Average waiting time:",
                  round(valid_waiting.mean(), 2), "minutes")
            print("Maximum waiting time:",
                  round(valid_waiting.max(), 2), "minutes")
            print("Minimum waiting time:",
                  round(valid_waiting.min(), 2), "minutes")

        print("\nService duration analysis:")
        print("Queues with valid service durations:", len(valid_service))

        if not valid_service.empty:
            print("Average service duration:",
                  round(valid_service.mean(), 2), "minutes")
            print("Maximum service duration:",
                  round(valid_service.max(), 2), "minutes")
            print("Minimum service duration:",
                  round(valid_service.min(), 2), "minutes")

        print("\n============================================")

                # Chart 1: Waiting time by queue
        waiting_data = df.dropna(subset=["WAITING_MINUTES"])

        if not waiting_data.empty:
            plt.figure(figsize=(10, 5))
            plt.bar(
                waiting_data["QUEUE_NUMBER"],
                waiting_data["WAITING_MINUTES"]
            )
            plt.title("Patient Waiting Time by Queue")
            plt.xlabel("Queue Number")
            plt.ylabel("Waiting Time (Minutes)")
            plt.xticks(rotation=45)
            plt.tight_layout()
            plt.savefig(
                os.path.join(CHARTS_DIR, "queue_waiting_time.png")
            )
            plt.close()

        # Chart 2: Service duration by queue
        service_data = df.dropna(subset=["SERVICE_MINUTES"])

        if not service_data.empty:
            plt.figure(figsize=(10, 5))
            plt.bar(
                service_data["QUEUE_NUMBER"],
                service_data["SERVICE_MINUTES"]
            )
            plt.title("Service Duration by Queue")
            plt.xlabel("Queue Number")
            plt.ylabel("Service Duration (Minutes)")
            plt.xticks(rotation=45)
            plt.tight_layout()
            plt.savefig(
                os.path.join(CHARTS_DIR, "queue_service_duration.png")
            )
            plt.close()

        print("\nTwo queue performance charts saved successfully.")

    except Exception as error:
        print("Queue analysis failed:", error)

    finally:
        connection.close()


if __name__ == "__main__":
    analyze_queue_performance()
