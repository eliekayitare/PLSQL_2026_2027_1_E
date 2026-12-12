from pathlib import Path
import pandas as pd

DATA_FILE = Path(__file__).resolve().parent.parent / "Data_set" / "raw_land_data.csv"
REPORT_FILE = Path(__file__).resolve().parent / "data_profile.csv"


def main():
    df = pd.read_csv(DATA_FILE)
    profile = pd.DataFrame({
        "column": df.columns,
        "dtype": [str(dtype) for dtype in df.dtypes],
        "null_count": df.isna().sum().values,
        "blank_count": df.apply(
            lambda column: column.astype("string").str.strip().eq("").sum()
        ).values,
        "unique_count": df.nunique(dropna=True).values,
    })
    profile.to_csv(REPORT_FILE, index=False)

    print(f"Rows: {len(df):,}")
    print(f"Columns: {len(df.columns)}")
    print(f"Unique parcel IDs: {df['parcel_id'].nunique():,}")
    print(f"Duplicate parcel rows: {df.duplicated('parcel_id', keep=False).sum():,}")
    print(profile.to_string(index=False))


if __name__ == "__main__":
    main()
