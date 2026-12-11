
import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FILE = ROOT / "data" / "processed" / "forecasting_dataset_usd.csv"

total = 0
missing_usd = 0
invalid_usd = 0

with FILE.open("r", encoding="utf-8-sig", newline="") as f:
    reader = csv.DictReader(f)

    columns = reader.fieldnames

    for row in reader:
        total += 1
        value = (row.get("USD_PRICE") or "").strip()

        if not value:
            missing_usd += 1
        else:
            try:
                if float(value) <= 0:
                    invalid_usd += 1
            except ValueError:
                invalid_usd += 1

print("\nUSD DATASET VERIFICATION")
print("=" * 40)
print("Columns:", len(columns))
print("Records:", total)
print("Expected:", 1389540)
print("Missing USD prices:", missing_usd)
print("Invalid USD prices:", invalid_usd)
print("RESULT:", "PASS" if (
    total == 1389540
    and missing_usd == 0
    and invalid_usd == 0
) else "CHECK REQUIRED")
