"""
UHIS phase 2, step 1: change the FORMAT of the EICV7 files, nothing else.

Oracle cannot read Stata (.dta) files, so this script copies the columns UHIS
needs from each .dta file into a CSV file that an Oracle external table can read.

Rules (so that all data cleaning happens in PL/SQL, as required):
  * values are copied unchanged: codes stay codes (district 24, not "Huye"),
    missing values stay empty, bad values stay bad;
  * no row is dropped, no duplicate removed, nothing corrected;
  * the only change is the file format (.dta -> .csv), plus whole numbers
    stored by Stata as decimals are written without ".0" (3.0 -> 3).

Zones of the local data lake (all outside the Git repo, data is licensed):
  C:\\uhis\\data\\raw\\      the original .dta files, extracted once, never changed
  C:\\uhis\\data\\           the CSV files the external tables read
  eicv7_manifest.csv      catalogue: which file came from where, rows, columns, checksum
  eicv7_codes.csv         the code lists (value labels), e.g. water source 1 = "Piped..."

Run:  python data_prep\\convert_eicv.py "<path to Microdata.zip>" C:\\uhis\\data
"""
import csv
import hashlib
import sys
import zipfile
from pathlib import Path

import pandas as pd

# file key -> (member inside the zip, columns to keep, columns whose code list we export)
FILES = {
    "poverty": ("Cross_Section/CS_EICV7_poverty_file.dta",
                ["hhid", "clust", "province", "district", "ur", "member", "ae", "weight",
                 "pop_wt", "cons1", "cons1ae", "quintile", "poverty", "exp1", "exp4", "exp5",
                 "sol_jan"],   # consumption per adult equivalent, Jan 2024 prices (poverty status uses it)
                ["province", "district", "ur", "quintile", "poverty"]),
    "household": ("Cross_Section/CS_S01_S5_S7_Household.dta",
                  ["hhid", "s5cq1", "s5cq2a", "s5cq2b", "s5cq14", "s5cq16", "s5cq20a", "s5cq25"],
                  ["s5cq1", "s5cq14", "s5cq16", "s5cq20a", "s5cq25"]),
    "person": ("Cross_Section/CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person.dta",
               ["hhid", "pid", "s1q1", "s1q2", "s1q3y", "s1q14", "s3q2", "s3q3",
                "s3q7", "s3q8", "s3q9", "s3q10", "s3q11", "s3q12", "s4aq7"],
               ["s1q1", "s1q2", "s1q14", "s3q2", "s3q3", "s3q7", "s4aq7"]),
    "services": ("Cross_Section/CS_S5F_access_to_services.dta",
                 ["hhid", "s5fq0", "s5fq1", "s5fq3a", "s5fq3b", "s5fq4", "s5fq6"],
                 ["s5fq0", "s5fq1", "s5fq6"]),
    "vup_ds": ("Cross_Section/CS_S9D1_Direct_Support.dta",
               ["hhid", "pid", "s9d1q1", "s9d1q2", "s9d1q4"], ["s9d1q2"]),
    "vup_cpw": ("Cross_Section/CS_S9D2_Classic_Public_Work.dta",
                ["hhid", "pid", "s9d2q1", "s9d2q11"], ["s9d2q1"]),
    "vup_epw": ("Cross_Section/CS_S9D3_Expanded_Public_Work.dta",
                ["hhid", "pid", "s9d3q1", "s9d3q10"], ["s9d3q1"]),
    "nsds": ("Cross_Section/CS_S9D4_NSDS.dta",
             ["hhid", "pid", "s9d4q1", "s9d4q8a", "s9d4q8b", "s9d4q8c", "s9d4q8d"], ["s9d4q1"]),
    "vup_fs": ("Cross_Section/CS_S9D5_Financial_Services.dta",
               ["hhid", "pid", "s9d5q1", "s9d5q2", "s9d5q4"], ["s9d5q1", "s9d5q2"]),
    "transfers_in": ("Cross_Section/CS_S9B_transfers_in.dta",
                     ["hhid", "s9bq0", "s9bq7", "s9bq8"], ["s9bq0", "s9bq7"]),
    "other_exp": ("Cross_Section/CS_S9C_other_expenditure.dta",
                  ["hhid", "s9cq1", "s9cq2"], ["s9cq1"]),
    "savings": ("Cross_Section/CS_S10C_Savings.dta",
                ["hhid", "pid", "s10cq1", "s10cq4", "s10cq5", "s10cq6", "s10cq7", "s10cq8"],
                ["s10cq1", "s10cq4", "s10cq5", "s10cq6", "s10cq7", "s10cq8"]),
    # non-food spending; all rows are converted, PKG_IMPORT keeps the health items (decision D5)
    "exp_12m": ("Cross_Section/CS_S8A1_Expenditure.dta",
                ["hhid", "s8a1q0", "s8a1q2", "s8a1q3"], ["s8a1q0", "s8a1q2"]),
    "exp_4w": ("Cross_Section/CS_S8A2_Expenditure.dta",
               ["hhid", "s8a2q0", "s8a2q2", "s8a2q3"], ["s8a2q0", "s8a2q2"]),
}


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def whole_numbers_as_integers(df: pd.DataFrame) -> pd.DataFrame:
    """Stata often stores codes as decimals (3.0). Write them as 3. The value does not change."""
    for col in df.columns:
        s = df[col]
        if s.dtype == "float32":
            # single precision is written as 7.1912275e+06; as float64 the same value prints 7191227.5
            s = df[col] = s.astype("float64")
        if pd.api.types.is_float_dtype(s):
            known = s.dropna()
            if len(known) and (known % 1 == 0).all():
                df[col] = s.astype("Int64")
    return df


def code_list(path: Path, columns: list, key: str) -> list:
    """Pair every code found in a column with its label from the .dta file."""
    rows = []
    codes = pd.read_stata(path, columns=columns, convert_categoricals=False)
    for col in columns:
        try:
            labels = pd.read_stata(path, columns=[col], convert_categoricals=True)[col]
        except ValueError as e:          # Stata label set that pandas cannot turn into categories
            print(f"    (no code list for {col}: {e})")
            continue
        pairs = pd.DataFrame({"code": codes[col], "label": labels}).dropna().drop_duplicates()
        for code, label in sorted(pairs.itertuples(index=False), key=lambda p: p[0]):
            if str(code) != str(label):   # a label equal to the code means "no label"
                rows.append([key, col, int(code) if float(code).is_integer() else code, label])
    return rows


def main(zip_path: str, data_dir: str) -> None:
    out = Path(data_dir)
    raw = out / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    manifest, codes = [], []

    with zipfile.ZipFile(zip_path) as z:
        for key, (member, columns, coded) in FILES.items():
            dta = raw / Path(member).name
            if not dta.exists():                      # raw zone: extract once, never overwrite
                with z.open(member) as src, open(dta, "wb") as dst:
                    dst.write(src.read())

            df = pd.read_stata(dta, columns=columns, convert_categoricals=False)
            df = whole_numbers_as_integers(df)
            csv_path = out / f"eicv7_{key}.csv"
            df.to_csv(csv_path, index=False, encoding="utf-8", lineterminator="\n")

            manifest.append([key, csv_path.name, member, len(df), len(df.columns), sha256(dta)])
            print(f"{key:<13} {len(df):>9,} rows  {len(df.columns):>3} columns  -> {csv_path.name}")
            codes += code_list(dta, coded, key)

    # lineterminator "\n": csv.writer ends lines with "\r\n" by default, and the external
    # tables split lines on LF only, so the "\r" would stick to the last field.
    with open(out / "eicv7_manifest.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["file_key", "csv_file", "source_member", "rows", "columns", "source_sha256"])
        w.writerows(manifest)
    with open(out / "eicv7_codes.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["file_key", "column_name", "code", "label"])
        w.writerows(codes)
    print(f"\nmanifest: {len(manifest)} files   code list: {len(codes)} codes   folder: {out}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
