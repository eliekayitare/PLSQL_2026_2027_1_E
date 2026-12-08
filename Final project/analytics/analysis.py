
import pandas as pd
from database import get_connection

import matplotlib.pyplot as plt
import seaborn as sns
from pathlib import Path


def analyze_appointments():
    connection = get_connection()

    if connection is None:
        return

    try:
        # Retrieve appointment records from Oracle
        query = """
            SELECT
                A.APPOINTMENT_ID,
                A.APPOINTMENT_DATE,
                A.APPOINTMENT_STATUS,
                A.DEPARTMENT_ID,
                D.DEPARTMENT_NAME,
                A.STAFF_ID,
                A.SERVICE_ID
            FROM APPOINTMENTS A
            JOIN DEPARTMENTS D
                ON A.DEPARTMENT_ID = D.DEPARTMENT_ID
        """

        df = pd.read_sql(query, connection)

        print("\nEarliest appointment date:")
        print(df["APPOINTMENT_DATE"].min())

        print("\nLatest appointment date:")
        print(df["APPOINTMENT_DATE"].max())

        print("\nAppointments in the future:")
        print(
            df[df["APPOINTMENT_DATE"] > pd.Timestamp.now()]
            [["APPOINTMENT_ID", "APPOINTMENT_DATE", "APPOINTMENT_STATUS"]]
            .tail(10)
        )
        # Upcoming active appointments
        upcoming_appointments = df[
            (df["APPOINTMENT_DATE"] > pd.Timestamp.now()) &
            (df["APPOINTMENT_STATUS"].isin(["Scheduled", "Confirmed"]))
        ]

        print("\nUpcoming Active Appointments:", len(upcoming_appointments))
        print("\nUpcoming Appointments by Status:")
        print(upcoming_appointments["APPOINTMENT_STATUS"].value_counts())

        print("\n========== DQMS APPOINTMENT ANALYTICS ==========")

        # 1. Total appointments
        print("\nTotal appointments:", len(df))

        # 2. Appointments by status
        print("\nAppointments by Status:")
        print(df["APPOINTMENT_STATUS"].value_counts())

        # Appointment status percentages
        status_percentages = (
            df["APPOINTMENT_STATUS"]
            .value_counts(normalize=True)
            .mul(100)
            .round(2)
        )

        print("\nAppointment Status Percentages:")
        print(status_percentages)

        # 3. Appointments by department
        print("\nAppointments by Department:")
        department_counts = df["DEPARTMENT_NAME"].value_counts()
        print(department_counts)

        # Appointments by day of the week
        df["DAY_OF_WEEK"] = df["APPOINTMENT_DATE"].dt.day_name()
        daily_appointments = df["DAY_OF_WEEK"].value_counts()

        print("\nAppointments by Day of the Week:")
        print(daily_appointments)

        # Appointments by hour
        df["APPOINTMENT_HOUR"] = df["APPOINTMENT_DATE"].dt.hour

        hourly_appointments = (
            df["APPOINTMENT_HOUR"]
            .value_counts()
            .sort_index()
        )

        print("\nAppointments by Hour:")
        print(hourly_appointments)

        
        # 4. Appointment trends by month
        df["APPOINTMENT_DATE"] = pd.to_datetime(
            df["APPOINTMENT_DATE"]
        )

        monthly_trends = (
            df.groupby(df["APPOINTMENT_DATE"].dt.to_period("M"))
            .size()
        )

                # Prepare chart output folder
        chart_folder = Path(__file__).parent / "charts"
        chart_folder.mkdir(exist_ok=True)

        sns.set_theme(style="whitegrid")

        # 6. Appointments by hour chart
        plt.figure(figsize=(12, 5))

        sns.barplot(
            x=hourly_appointments.index,
            y=hourly_appointments.values
        )

        plt.title("Appointments by Hour of the Day")
        plt.xlabel("Hour (24-hour format)")
        plt.ylabel("Number of Appointments")
        plt.xticks(range(24))
        plt.tight_layout()

        plt.savefig(chart_folder / "appointments_by_hour.png")
        plt.show()
        plt.close()
        

        # 1. Appointment status chart
        plt.figure(figsize=(9, 5))
        status_counts = df["APPOINTMENT_STATUS"].value_counts()
        sns.barplot(
            x=status_counts.index,
            y=status_counts.values
        )

        plt.title("DQMS Appointments by Status")
        plt.xlabel("Appointment Status")
        plt.ylabel("Number of Appointments")
        plt.tight_layout()

        plt.savefig(chart_folder / "appointment_status.png")
        plt.show()
        plt.close()

        # 5. Appointment status percentage chart
        plt.figure(figsize=(8, 8))

        plt.pie(
            status_counts,
            labels=status_counts.index,
            autopct="%1.2f%%",
            startangle=90
        )

        plt.title("Appointment Status Percentages")
        plt.tight_layout()
        plt.savefig(chart_folder / "appointment_status_percentage.png")
        plt.show()
        plt.close()

        # 2. Monthly appointment trend
        plt.figure(figsize=(12, 5))

        monthly_trends.plot(kind="line", marker="o")

        plt.title("Monthly Appointment Trends")
        plt.xlabel("Month")
        plt.ylabel("Number of Appointments")
        plt.xticks(rotation=45)
        plt.tight_layout()

        plt.savefig(chart_folder / "monthly_trends.png")
        plt.show()
        plt.close()

        # 3. Department distribution using department names
        plt.figure(figsize=(11, 6))

        department_counts = df["DEPARTMENT_NAME"].value_counts()

        sns.barplot(
            x=department_counts.values,
            y=department_counts.index
        )

        plt.title("Appointments by Department")
        plt.xlabel("Number of Appointments")
        plt.ylabel("Department")
        plt.tight_layout()

        plt.savefig(chart_folder / "department_distribution.png")
        plt.show()
        plt.close()
        # 4. Appointments by day of the week
        day_order = [
            "Monday", "Tuesday", "Wednesday",
            "Thursday", "Friday", "Saturday", "Sunday"
        ]

        daily_appointments = (
            df["APPOINTMENT_DATE"]
            .dt.day_name()
            .value_counts()
            .reindex(day_order)
        )

        plt.figure(figsize=(10, 5))
        sns.barplot(
            x=daily_appointments.index,
            y=daily_appointments.values
        )

        plt.title("Appointments by Day of the Week")
        plt.xlabel("Day")
        plt.ylabel("Number of Appointments")
        plt.xticks(rotation=30)
        plt.tight_layout()
        plt.savefig(chart_folder / "appointments_by_weekday.png")
        plt.show()
        plt.close()

        print("\nSix charts saved successfully in the charts folder.")


        print("\nMonthly Appointment Trends:")
        print(monthly_trends)

    except Exception as error:
        print("Analytics error:", error)

    finally:
        connection.close()


if __name__ == "__main__":
    analyze_appointments()
