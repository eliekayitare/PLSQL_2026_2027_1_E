
import sys
from pathlib import Path

import pandas as pd
import matplotlib.pyplot as plt

project_root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(project_root))

from app.appcomponents.db import get_connection

output_dir = project_root / "data" / "processed" / "reports"
output_dir.mkdir(parents=True, exist_ok=True)


def fetch_data(query):
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(query)
            columns = [column[0].lower() for column in cursor.description]
            rows = cursor.fetchall()

    return pd.DataFrame(rows, columns=columns)


def save_chart(data, x, y, title, xlabel, ylabel, filename):
    if data.empty:
        print(f"No data available for {title}")
        return

    plt.figure(figsize=(10, 6))
    plt.bar(data[x].astype(str), data[y])
    plt.title(title)
    plt.xlabel(xlabel)
    plt.ylabel(ylabel)
    plt.xticks(rotation=45, ha="right")
    plt.tight_layout()
    plt.savefig(output_dir / filename, dpi=300)
    plt.close()

    print(f"Generated: {filename}")


def main():
    # 1. vehicle utilization
    vehicles = fetch_data("""
        select v.plate_no,
               count(t.trip_id) as total_trips
        from vehicles v
        left join trips t on v.vehicle_id = t.vehicle_id
        group by v.vehicle_id, v.plate_no
        order by total_trips desc
    """)

    save_chart(
        vehicles.head(10),
        "plate_no",
        "total_trips",
        "Top 10 Vehicles by Trip Count",
        "Vehicle Plate",
        "Number of Trips",
        "vehicle_utilization.png"
    )

    # 2. fuel consumption by vehicle
    fuel = fetch_data("""
        select vehicle_id,
               sum(total_liters) as total_liters
        from vw_fuel_efficiency
        group by vehicle_id
        order by total_liters desc
    """)

    save_chart(
        fuel,
        "vehicle_id",
        "total_liters",
        "Fuel Consumption by Vehicle",
        "Vehicle ID",
        "Total Litres",
        "fuel_consumption.png"
    )

    # 3. highest transportation costs
    costs = fetch_data("""
        select trip_id,
               total_trip_cost
        from vw_trip_costs
        order by total_trip_cost desc
    """)

    save_chart(
        costs.head(10),
        "trip_id",
        "total_trip_cost",
        "Top 10 Most Expensive Trips",
        "Trip ID",
        "Total Trip Cost",
        "trip_costs.png"
    )

    # 4. outstanding invoice balances
    invoices = fetch_data("""
        select invoice_no,
               balance
        from vw_outstanding_invoices
        order by balance desc
    """)

    save_chart(
        invoices.head(10),
        "invoice_no",
        "balance",
        "Top 10 Outstanding Invoice Balances",
        "Invoice Number",
        "Outstanding Balance",
        "outstanding_invoices.png"
    )

    print("\nReport generation completed.")
    print(f"Output directory: {output_dir}")


if __name__ == "__main__":
    main()
