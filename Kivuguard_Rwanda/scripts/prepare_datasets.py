
import csv
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parents[1]

RAW_DIR = BASE_DIR / "data" / "raw"
PROCESSED_DIR = BASE_DIR / "data" / "processed"

PROCESSED_DIR.mkdir(parents=True, exist_ok=True)


def prepare_methane():

    input_file = RAW_DIR / "Data Mendeley Repository.dat"
    output_file = PROCESSED_DIR / "methane_readings.csv"

    columns = [
        "depth_m",
        "pch4_mbar",
        "ch4_mmol_l",
        "ch4_percentage",
        "measurement_date",
        "source_name",
        "source_url",
        "notes"
    ]

    records = []

    with open(input_file, "r", encoding="utf-8-sig") as file:

        next(file)

        for line_number, line in enumerate(file, start=2):

            if not line.strip():
                continue

            values = line.split()

            if len(values) != 4:
                raise ValueError(
                    f"Unexpected format at line {line_number}"
                )

            records.append({
                "depth_m": values[0],
                "pch4_mbar": values[1],
                "ch4_mmol_l": values[2],
                "ch4_percentage": values[3],
                "measurement_date": "",
                "source_name": "Mendeley Data - Lake Kivu Methane",
                "source_url":
                    "https://data.mendeley.com/datasets/gzvgryw3s5/1",
                "notes": "Historical methane depth profile"
            })

    with open(
        output_file,
        "w",
        newline="",
        encoding="utf-8"
    ) as file:

        writer = csv.DictWriter(file, fieldnames=columns)

        writer.writeheader()
        writer.writerows(records)

    print("\nMETHANE DATASET")
    print(f"Records converted: {len(records)}")
    print(f"Saved to: {output_file}")


def inspect_weather():

    input_file = RAW_DIR / "lake_kivu_weather.csv"

    with open(input_file, encoding="utf-8-sig") as file:

        reader = csv.DictReader(file)

        total = 0
        districts = {}

        for row in reader:

            total += 1

            district = row["district"]

            districts[district] = districts.get(district, 0) + 1

    print("\nHISTORICAL WEATHER DATASET")

    for district, count in districts.items():
        print(f"{district}: {count:,} records")

    print(f"Total records: {total:,}")
    print("Original dataset preserved")


if __name__ == "__main__":

    print("=" * 50)
    print("KIVUGUARD RWANDA")
    print("Public Dataset Preparation")
    print("=" * 50)

    prepare_methane()
    inspect_weather()

    print("\n" + "=" * 50)
    print("DATASET PREPARATION COMPLETED")
    print("=" * 50)
