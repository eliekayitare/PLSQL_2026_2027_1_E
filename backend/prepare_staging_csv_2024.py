
from pathlib import Path
import pandas as pd

# Project paths
ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = ROOT / "data" / "raw" / "wfp_food_prices_2024.csv"
OUTPUT_DIR = ROOT / "data" / "processed" / "staging_import"
OUTPUT_FILE = OUTPUT_DIR / "wfp_food_prices_2024_staging.csv"

# The original WFP CSV schema
SOURCE_COLUMNS = [
    "countryiso3",
    "date",
    "admin1",
    "admin2",
    "market",
    "market_id",
    "latitude",
    "longitude",
    "category",
    "commodity",
    "commodity_id",
    "unit",
    "priceflag",
    "pricetype",
    "currency",
    "price",
    "usdprice",
]

# Corresponding staging-table column names
RAW_COLUMNS = [
    "RAW_COUNTRYISO3",
    "RAW_DATE",
    "RAW_ADMIN1",
    "RAW_ADMIN2",
    "RAW_MARKET",
    "RAW_MARKET_ID",
    "RAW_LATITUDE",
    "RAW_LONGITUDE",
    "RAW_CATEGORY",
    "RAW_COMMODITY",
    "RAW_COMMODITY_ID",
    "RAW_UNIT",
    "RAW_PRICEFLAG",
    "RAW_PRICETYPE",
    "RAW_CURRENCY",
    "RAW_PRICE",
    "RAW_USDPRICE",
]

OUTPUT_COLUMNS = [
    "LOAD_RUN_ID",
    "SOURCE_ROW_NUMBER",
    *RAW_COLUMNS,
    "VALIDATION_STATUS",
    "VALIDATION_MESSAGE",
]


def main() -> None:
    if not SOURCE_FILE.is_file():
        raise FileNotFoundError(
            f"2024 source file not found: {SOURCE_FILE}"
        )

    # Verify the original CSV header before processing.
    source_header = pd.read_csv(
        SOURCE_FILE,
        nrows=0,
        encoding="utf-8-sig",
    ).columns.tolist()

    if source_header != SOURCE_COLUMNS:
        raise ValueError(
            "The 2024 CSV columns do not match the expected WFP schema."
        )

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    # Remove an older prepared output to avoid appending duplicate data.
    if OUTPUT_FILE.exists():
        OUTPUT_FILE.unlink()

    total_rows = 0
    chunk_size = 50_000

    print("Preparing WFP 2024 staging CSV...")

    for chunk in pd.read_csv(
        SOURCE_FILE,
        dtype=str,
        keep_default_na=False,
        encoding="utf-8-sig",
        chunksize=chunk_size,
        on_bad_lines="error",
    ):
        # Preserve original values as text.
        chunk = chunk.rename(
            columns=dict(zip(SOURCE_COLUMNS, RAW_COLUMNS))
        )

        row_count = len(chunk)

        # Load run 2 is the registered 2024 run.
        chunk.insert(0, "LOAD_RUN_ID", "2")

        # Source row number starts at 2 because row 1 is the CSV header.
        first_source_row = total_rows + 2

        chunk.insert(
            1,
            "SOURCE_ROW_NUMBER",
            range(first_source_row, first_source_row + row_count),
        )

        # Every imported record starts pending PL/SQL validation.
        chunk["VALIDATION_STATUS"] = "PENDING"
        chunk["VALIDATION_MESSAGE"] = ""

        chunk = chunk[OUTPUT_COLUMNS]

        chunk.to_csv(
            OUTPUT_FILE,
            mode="a",
            index=False,
            header=(total_rows == 0),
            encoding="utf-8",
        )

        total_rows += row_count
        print(f"Prepared {total_rows:,} rows...")

    if total_rows == 0:
        raise RuntimeError("The 2024 source file contains no data rows.")

    print("\n2024 staging CSV prepared successfully.")
    print(f"Total source records: {total_rows:,}")
    print(f"Output file: {OUTPUT_FILE}")
    print(f"Output size: {OUTPUT_FILE.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
