
import csv
from pathlib import Path
from datetime import date
from decimal import Decimal, InvalidOperation

# Project paths
ROOT = Path(__file__).resolve().parents[1]
CSV_FILE = ROOT / "data" / "processed" / "forecasting_dataset.csv"

MONTHS = {
    "JAN": 1, "FEB": 2, "MAR": 3, "APR": 4,
    "MAY": 5, "JUN": 6, "JUL": 7, "AUG": 8,
    "SEP": 9, "OCT": 10, "NOV": 11, "DEC": 12
}


def parse_date(value):
    """Parse Oracle date values such as 15-JAN-23."""
    value = (value or "").strip().upper()

    if not value:
        return None

    try:
        return date.fromisoformat(value[:10])
    except ValueError:
        pass

    try:
        day, month, year = value.split("-")
        year = int(year)

        if year < 100:
            year += 2000 if year <= 68 else 1900

        return date(year, MONTHS[month[:3]], int(day))
    except (ValueError, KeyError):
        return None


def parse_price(value):
    """Return a Decimal value or identify an invalid number."""
    value = (value or "").strip()

    if not value:
        return None, False

    try:
        number = Decimal(value)

        if not number.is_finite():
            return None, True

        return number, False

    except InvalidOperation:
        return None, True


def main():
    if not CSV_FILE.exists():
        raise FileNotFoundError(
            f"Forecasting CSV not found: {CSV_FILE}"
        )

    print("\nFORECASTING DATASET QUALITY AUDIT")
    print("=" * 50)

    total_rows = 0
    invalid_dates = 0
    invalid_local_prices = 0
    nonpositive_local_prices = 0
    invalid_usd_prices = 0
    nonpositive_usd_prices = 0
    missing_values = {}
    malformed_rows = 0

    first_date = None
    last_date = None

    with CSV_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        if not reader.fieldnames:
            raise ValueError("CSV header is missing.")

        reader.fieldnames = [
            name.strip() for name in reader.fieldnames
        ]

        required_columns = {
            "OBSERVATION_DATE",
            "LOCAL_PRICE",
            "USD_PRICE"
        }

        missing_columns = required_columns - set(reader.fieldnames)

        if missing_columns:
            raise ValueError(
                f"Required columns are missing: {missing_columns}"
            )

        missing_values = {
            column: 0 for column in reader.fieldnames
        }

        for row in reader:
            total_rows += 1

            if None in row or any(
                row.get(column) is None
                for column in reader.fieldnames
            ):
                malformed_rows += 1

            for column in reader.fieldnames:
                value = row.get(column)

                if value is None or not value.strip():
                    missing_values[column] += 1

            # Date validation
            observation_date = parse_date(
                row.get("OBSERVATION_DATE")
            )

            if observation_date is None:
                invalid_dates += 1
            else:
                if first_date is None or observation_date < first_date:
                    first_date = observation_date

                if last_date is None or observation_date > last_date:
                    last_date = observation_date

            # Local price validation
            local_price, local_invalid = parse_price(
                row.get("LOCAL_PRICE")
            )

            if local_invalid:
                invalid_local_prices += 1
            elif local_price is not None and local_price <= 0:
                nonpositive_local_prices += 1

            # USD price validation
            usd_price, usd_invalid = parse_price(
                row.get("USD_PRICE")
            )

            if usd_invalid:
                invalid_usd_prices += 1
            elif usd_price is not None and usd_price <= 0:
                nonpositive_usd_prices += 1

    print("\nDATASET SUMMARY")
    print("-" * 50)
    print("Total records:", total_rows)
    print("Total columns:", len(reader.fieldnames))
    print("Expected records:", "1,390,020")
    print("Record count matches:", total_rows == 1390020)

    print("\nMISSING VALUES")
    print("-" * 50)

    for column, count in missing_values.items():
        if count > 0:
            print(f"{column}: {count}")

    print("\nDATE VALIDATION")
    print("-" * 50)
    print("Invalid dates:", invalid_dates)
    print("First date:", first_date)
    print("Last date:", last_date)

    print("\nPRICE VALIDATION")
    print("-" * 50)
    print("Invalid local prices:", invalid_local_prices)
    print("Non-positive local prices:", nonpositive_local_prices)
    print("Invalid USD prices:", invalid_usd_prices)
    print("Non-positive USD prices:", nonpositive_usd_prices)

    print("\nSTRUCTURE VALIDATION")
    print("-" * 50)
    print("Malformed rows:", malformed_rows)

    print("\nAUDIT COMPLETED")
    print("=" * 50)


if __name__ == "__main__":
    main()
