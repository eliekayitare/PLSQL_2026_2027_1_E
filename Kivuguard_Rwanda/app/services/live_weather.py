
import requests
import csv
from pathlib import Path
from datetime import datetime, timezone

BASE_DIR = Path(__file__).resolve().parents[2]
OUTPUT_FILE = BASE_DIR / "data" / "live" / "current_weather.csv"

API_URL = "https://api.open-meteo.com/v1/forecast"

DISTRICTS = {
    "Rubavu": (-1.70, 29.25),
    "Rutsiro": (-1.95, 29.30),
    "Karongi": (-2.06, 29.35),
    "Nyamasheke": (-2.33, 29.12),
    "Rusizi": (-2.48, 28.90)
}

VARIABLES = [
    "temperature_2m",
    "relative_humidity_2m",
    "precipitation",
    "rain",
    "weather_code",
    "surface_pressure",
    "wind_speed_10m",
    "wind_direction_10m",
    "wind_gusts_10m"
]


def get_live_weather():

    records = []

    for district, coordinates in DISTRICTS.items():

        latitude, longitude = coordinates

        params = {
            "latitude": latitude,
            "longitude": longitude,
            "current": ",".join(VARIABLES),
            "timezone": "Africa/Kigali",
            "wind_speed_unit": "kmh",
            "precipitation_unit": "mm",
            "temperature_unit": "celsius"
        }

        try:
            response = requests.get(
                API_URL,
                params=params,
                timeout=30
            )

            response.raise_for_status()

            data = response.json()
            current = data["current"]

            record = {
                "district": district,
                "latitude": latitude,
                "longitude": longitude,
                "observation_time": current["time"],
                "interval_seconds": current["interval"],
                "retrieved_at_utc": datetime.now(
                    timezone.utc
                ).isoformat(),
                "source": "Open-Meteo",
                "data_status": "AVAILABLE"
            }

            for variable in VARIABLES:
                record[variable] = current[variable]

                if current[variable] is None:
                    record["data_status"] = "INCOMPLETE"

            records.append(record)

            print(f"\nDistrict: {district}")
            print(f"Time: {current['time']}")
            print(f"Temperature: {current['temperature_2m']} C")
            print(f"Wind speed: {current['wind_speed_10m']} km/h")
            print(f"Wind gusts: {current['wind_gusts_10m']} km/h")
            print(f"Rain: {current['rain']} mm")
            print(f"Status: {record['data_status']}")

        except (requests.RequestException, KeyError, ValueError) as error:

            records.append({
                "district": district,
                "latitude": latitude,
                "longitude": longitude,
                "retrieved_at_utc": datetime.now(
                    timezone.utc
                ).isoformat(),
                "source": "Open-Meteo",
                "data_status": "UNAVAILABLE"
            })

            print(f"\n{district}: Weather unavailable")
            print(error)

    return records


def save_weather(records):

    OUTPUT_FILE.parent.mkdir(
        parents=True,
        exist_ok=True
    )

    columns = [
        "district",
        "latitude",
        "longitude",
        "observation_time",
        "interval_seconds",
        "retrieved_at_utc",
        "source",
        "data_status"
    ] + VARIABLES

    temporary_file = OUTPUT_FILE.with_suffix(".tmp")

    with open(
        temporary_file,
        "w",
        newline="",
        encoding="utf-8"
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=columns
        )

        writer.writeheader()
        writer.writerows(records)

    temporary_file.replace(OUTPUT_FILE)

    print("\n" + "=" * 45)
    print("Weather update completed")
    print(f"District records: {len(records)}")
    print(f"Saved to: {OUTPUT_FILE}")
    print("=" * 45)


if __name__ == "__main__":

    print("=" * 45)
    print("KIVUGUARD RWANDA")
    print("Live Weather Monitoring Service")
    print("=" * 45)

    weather_records = get_live_weather()
    save_weather(weather_records)
