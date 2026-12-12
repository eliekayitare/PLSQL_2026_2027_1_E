from pathlib import Path
import csv
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
DATA_FILE = ROOT / "Data_set" / "raw_land_data.csv"


def test_dataset_meets_row_requirement():
    with DATA_FILE.open("r", encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle))
    assert len(rows) > 10_000


def test_required_columns_exist():
    with DATA_FILE.open("r", encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        columns = set(reader.fieldnames or [])
    assert {
        "parcel_id", "province", "district", "sector", "land_right_type",
        "current_status", "holder_name", "evidence_type", "occupation_years",
        "transaction_date", "application_status", "dispute_status",
    }.issubset(columns)


def test_ai_code_has_no_table_names():
    ai_code = (ROOT / "Big_data" / "ai_chatbot.py").read_text(encoding="utf-8")
    for forbidden in ("LAND_PARCELS", "REGISTRATION_APPLICATIONS", "USERS", "AUDIT_LOG"):
        assert forbidden not in ai_code


def test_eda_pipeline_merges_district_case_variants():
    from eda_and_prediction import load_and_clean

    raw = pd.read_csv(DATA_FILE)
    cleaned = load_and_clean()
    expected_names = (
        raw["district"].dropna().astype("string").str.strip().str.casefold().nunique()
    )
    assert cleaned["district"].dropna().nunique() == expected_names
