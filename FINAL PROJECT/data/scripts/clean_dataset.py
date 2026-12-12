
from pathlib import Path
import pandas as pd

# FindBack dataset paths
PROJECT_DIR = Path(__file__).resolve().parents[2]
RAW_FILE = PROJECT_DIR / "data" / "raw" / "lost and founds.csv"
CLEANED_DIR = PROJECT_DIR / "data" / "cleaned"
OUTPUT_FILE = CLEANED_DIR / "lost_and_founds_cleaned.csv"


def clean_dataset():
    if not RAW_FILE.exists():
        raise FileNotFoundError(f"Original dataset not found: {RAW_FILE}")

    CLEANED_DIR.mkdir(parents=True, exist_ok=True)

    # Load the original dataset
    df = pd.read_csv(RAW_FILE, encoding="utf-8-sig")

    original_rows = len(df)

    # Standardize column names
    df.columns = (
        df.columns.astype(str)
        .str.strip()
        .str.lower()
        .str.replace(r"\s+", "_", regex=True)
    )

    # Remove completely empty rows
    empty_rows = int(df.isna().all(axis=1).sum())
    df = df.dropna(how="all")

    # Remove leading/trailing spaces from text columns
    for column in df.select_dtypes(include=["object", "string"]).columns:
        df[column] = df[column].str.strip()
        df[column] = df[column].replace("", pd.NA)

    # Remove exact duplicate rows
    duplicate_rows = int(df.duplicated().sum())
    df = df.drop_duplicates()

    # Save a separate cleaned dataset
    df.to_csv(OUTPUT_FILE, index=False, encoding="utf-8")

    print("FINDBACK DATA CLEANING REPORT")
    print("-" * 40)
    print(f"Original rows: {original_rows}")
    print(f"Completely empty rows removed: {empty_rows}")
    print(f"Duplicate rows removed: {duplicate_rows}")
    print(f"Cleaned rows: {len(df)}")
    print(f"Output file: {OUTPUT_FILE}")
    print("Original dataset was not modified.")


if __name__ == "__main__":
    clean_dataset()
