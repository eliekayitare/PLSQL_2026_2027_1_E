"""
Clean Water Access Tracker
File   : extract_dhs.py
Purpose: Read the Rwanda DHS 2019-20 Household Recode (RWHR81FL) and
         Household Member Recode (RWPR81FL), Stata .dta or SPSS .sav,
         and write the needed columns to data/households_raw.csv and
         data/members_raw.csv for the Oracle external tables.
Usage  : python extract_dhs.py data/RWHR81FL.DTA data/RWPR81FL.DTA
"""
import sys
from pathlib import Path

import pandas as pd
import pyreadstat

HH_COLUMNS = {
    "hhid": "hhid",
    "shdistrict": "district_name",
    "hv024": "province_code",
    "hv025": "area_code",
    "hv201": "water_source",
    "hv204": "minutes_water",
    "hv237": "treats_water",
    "hv205": "toilet_type",
    "hv206": "electricity",
    "hv009": "hh_size",
    "hv005": "weight_raw",
}

PR_COLUMNS = {
    "hhid": "hhid",
    "hvidx": "line_no",
    "hv102": "usual_resident",
    "hv104": "sex_code",
    "hv105": "age_raw",
    "hv106": "edu_code",
}

DATA_DIR = Path(__file__).resolve().parent.parent / "data"


def read_file(path: Path):
    suffix = path.suffix.lower()
    if suffix == ".dta":
        return pyreadstat.read_dta(str(path), apply_value_formats=False)
    if suffix == ".sav":
        return pyreadstat.read_sav(str(path), apply_value_formats=False)
    sys.exit(f"{path.name}: file must be .dta or .sav")


def as_code(value):
    return "" if pd.isna(value) else str(int(value))


def select(df, columns, name):
    df.columns = [c.lower() for c in df.columns]
    missing = [c for c in columns if c not in df.columns]
    if missing:
        sys.exit(f"{name}: columns not found: {missing}")
    return df[list(columns)].copy()


def show_counts(df, cols):
    for col in cols:
        print(f"\n{col}:")
        print(df[col].value_counts(dropna=False).sort_index().to_string())


def extract_households(path: Path):
    df, meta = read_file(path)
    out = select(df, HH_COLUMNS, path.name)

    label_sets = {k.lower(): v for k, v in meta.variable_to_label.items()}
    dist_labels = meta.value_labels.get(label_sets.get("shdistrict"), {})
    out["shdistrict"] = out["shdistrict"].map(
        lambda v: dist_labels.get(v, v) if pd.notna(v) else ""
    )
    for col in HH_COLUMNS:
        if col not in ("hhid", "shdistrict"):
            out[col] = out[col].map(as_code)
    out["hhid"] = out["hhid"].astype(str).str.strip()
    out = out.rename(columns=HH_COLUMNS)

    dest = DATA_DIR / "households_raw.csv"
    out.to_csv(dest, index=False)
    print(f"Wrote {len(out):,} household rows to {dest}")
    show_counts(out, ["district_name", "water_source", "toilet_type",
                      "treats_water", "electricity", "area_code"])
    m = pd.to_numeric(out["minutes_water"], errors="coerce")
    print("\nminutes_water special codes (>= 900):")
    print(m[m >= 900].value_counts().sort_index().to_string())


def extract_members(path: Path):
    df, _ = read_file(path)
    out = select(df, PR_COLUMNS, path.name)
    for col in PR_COLUMNS:
        if col != "hhid":
            out[col] = out[col].map(as_code)
    out["hhid"] = out["hhid"].astype(str).str.strip()
    out = out.rename(columns=PR_COLUMNS)

    dest = DATA_DIR / "members_raw.csv"
    out.to_csv(dest, index=False)
    print(f"\nWrote {len(out):,} member rows to {dest}")
    show_counts(out, ["usual_resident", "sex_code", "edu_code"])
    a = pd.to_numeric(out["age_raw"], errors="coerce")
    print("\nage_raw above 95:")
    print(a[a > 95].value_counts().sort_index().to_string())


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit("Usage: python extract_dhs.py data/RWHR81FL.DTA [data/RWPR81FL.DTA]")
    DATA_DIR.mkdir(exist_ok=True)
    extract_households(Path(sys.argv[1]))
    if len(sys.argv) == 3:
        extract_members(Path(sys.argv[2]))


if __name__ == "__main__":
    main()
