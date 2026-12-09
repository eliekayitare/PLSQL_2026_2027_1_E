
import requests
import csv
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = BASE_DIR / "data" / "raw"
DATA_DIR.mkdir(parents=True, exist_ok=True)

URL = "https://archive-api.open-meteo.com/v1/archive"

DISTRICTS = {
    "Rubavu": (-1.70, 29.25),
    "Karongi": (-2.06, 29.35),
    "Rusizi": (-2.48, 28.90),
    "Rutsiro": (-1.95, 29.32),
    "Nyamasheke": (-2.32, 29.14)
}

variables = [
    "temperature_2m",
    "relative_humidity_2m",
    "rain",
    "wind_speed_10m",
    "wind_direction_10m",
    "wind_gusts_10m",
    "surface_pressure",
    "weather_code"
]

rows = []

for district, coordinates in DISTRICTS.items():

    print(f"Downloading {district} weather data...")

    params = {
        "latitude": coordinates[0],
        "longitude": coordinates[1],
        "start_date": "2020-01-01",
        "end_date": "2025-12-31",
        "hourly": ",".join(variables),
        "timezone": "Africa/Kigali",
        "wind_speed_unit": "kmh",
        "precipitation_unit": "mm",
        "models": "era5"
    }

    response = requests.get(
        URL,
        params=params,
        timeout=180
    )

    response.raise_for_status()

    result = response.json()
    hourly = result["hourly"]

    for i, timestamp in enumerate(hourly["time"]):

        row = {
            "district": district,
            "time": timestamp
        }

        for variable in variables:
            row[variable] = hourly[variable][i]

        row["latitude"] = result["latitude"]
        row["longitude"] = result["longitude"]

        rows.append(row)

    print(f"{district}: {len(hourly['time']):,} rows")

output = DATA_DIR / "lake_kivu_weather.csv"

columns = [
    "district",
    "time",
    *variables,
    "latitude",
    "longitude"
]

with open(output, "w", newline="", encoding="utf-8") as file:

    writer = csv.DictWriter(file, fieldnames=columns)
    writer.writeheader()
    writer.writerows(rows)

print("\nDOWNLOAD COMPLETED")
print(f"Total records: {len(rows):,}")
print(f"Saved to: {output}")

print("\nMISSING VALUES")

for column in columns:
    missing = sum(
        row[column] is None or row[column] == ""
        for row in rows
    )
    print(f"{column}: {missing}")

keys = [
    (row["district"], row["time"])
    for row in rows
]

duplicates = len(keys) - len(set(keys))

print(f"\nDuplicate records: {duplicates}")
