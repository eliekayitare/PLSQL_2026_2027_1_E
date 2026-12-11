"""
rsams_data.py - shared data access for the RSAMS notebooks.

* Credentials come from environment variables / the git-ignored .env file
  (never hard-coded).
* When the Oracle database is reachable, every frame is read from the
  database views (V_COLLISION_FACTS, V_AI_*), i.e. from the cleaned data the
  PL/SQL ETL loaded.
* When it is not (e.g. on a laptop without Oracle), the same frames are
  rebuilt from the raw CSV files applying the SAME cleaning rules as
  PKG_ETL, so the notebooks still run and produce identical numbers.
"""
from __future__ import annotations

import functools
import os
import zipfile
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
RAW = DATA / "raw"
(ROOT / "reports" / "figures").mkdir(parents=True, exist_ok=True)  # notebooks save their charts here
GUIDE = RAW / "dft-road-casualty-statistics-road-safety-open-dataset-data-guide-2025.xlsx"

try:
    from dotenv import load_dotenv
    load_dotenv(ROOT / ".env")
except ImportError:  # python-dotenv is optional
    pass


# ---------------------------------------------------------------------------
# Oracle connections
# ---------------------------------------------------------------------------
def connect(kind: str = "owner"):
    """kind = 'owner' (analysis), 'app' (execute packages only) or 'ai' (read-only views)."""
    import oracledb

    user = os.environ[f"RSAMS_{kind.upper()}_USER"]
    password = os.environ[f"RSAMS_{kind.upper()}_PASSWORD"]
    dsn = os.environ.get("ORACLE_DSN", "localhost:1521/XEPDB1")
    conn = oracledb.connect(user=user, password=password, dsn=dsn)
    if kind != "owner":
        with conn.cursor() as cur:
            cur.execute("ALTER SESSION SET CURRENT_SCHEMA = RSAMS")
    return conn


@functools.lru_cache(maxsize=1)
def oracle_available() -> bool:
    try:
        with connect("owner") as conn, conn.cursor() as cur:
            cur.execute("SELECT COUNT(*) FROM collisions")
            return cur.fetchone()[0] > 0
    except Exception as exc:  # noqa: BLE001 - any failure means "use CSV"
        print(f"Oracle not reachable ({type(exc).__name__}): using the CSV files with the same cleaning rules.")
        return False


def query(sql: str, params: dict | None = None, kind: str = "owner") -> pd.DataFrame:
    with connect(kind) as conn, conn.cursor() as cur:
        cur.execute(sql, params or {})
        cols = [d[0].lower() for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


# ---------------------------------------------------------------------------
# CSV fallback (mirrors PKG_ETL)
# ---------------------------------------------------------------------------
def _csv(name: str) -> pd.DataFrame:
    path = DATA / f"{name}_2025.csv"
    if not path.exists():
        zname = {"collisions": "collision", "vehicles": "vehicle", "casualties": "casualty"}[name]
        with zipfile.ZipFile(RAW / f"dft-road-casualty-statistics-{zname}-2025.zip") as z:
            member = [m for m in z.namelist() if m.endswith(".csv")][0]
            with z.open(member) as fh, open(path, "wb") as out:
                out.write(fh.read())
    return pd.read_csv(path, dtype=str)


def labels(add_2025_codes: bool = True) -> dict[str, dict]:
    g = pd.read_excel(GUIDE, sheet_name="2024_code_list")
    g.columns = ["table", "field", "code", "label", "note"]
    g = g[g["label"].notna() & g["code"].notna()]
    out: dict[str, dict] = {}
    for field, grp in g.groupby("field"):
        d = {}
        for code, label in zip(grp["code"], grp["label"]):
            try:
                d[int(float(code))] = str(label).strip()
            except (TypeError, ValueError):
                d[str(code).strip()] = str(label).strip()
        out[field] = d
    if add_2025_codes:  # re-coded by ONS in 2025, not yet in the guide
        out["local_authority_ons_district"].update({"E08000038": "Barnsley", "E08000039": "Sheffield"})
    return out


def _code(s: pd.Series) -> pd.Series:
    n = pd.to_numeric(s, errors="coerce")
    return n.where(n != -1)


def load_raw_clean() -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    """Raw CSVs with the PKG_ETL rules applied: rows without coordinates are
    rejected (with their vehicles/casualties), -1 codes become missing."""
    c, v, k = _csv("collisions"), _csv("vehicles"), _csv("casualties")
    c = c[c["latitude"].notna() & c["longitude"].notna()].copy()
    v = v[v["collision_index"].isin(c["collision_index"])].copy()
    k = k[k["collision_index"].isin(c["collision_index"])].copy()
    return c, v, k


def collision_facts() -> pd.DataFrame:
    """Same columns as the Oracle view V_COLLISION_FACTS."""
    if oracle_available():
        return query("SELECT * FROM v_collision_facts")
    lab = labels()
    c, _, _ = load_raw_clean()
    date = pd.to_datetime(c["date"], format="%d/%m/%Y")
    sev = _code(c["collision_severity"]).astype(int)
    f = pd.DataFrame({
        "collision_index": c["collision_index"].values,
        "collision_date": date.values,
        "collision_month": date.dt.month.values,
        "month_name": date.dt.strftime("%b").values,
        "day_of_week": ((date - pd.Timestamp("2023-01-01")).dt.days % 7 + 1).values,
        "hour_of_day": pd.to_numeric(c["time"].str[:2], errors="coerce").values,
        "police_force_code": _code(c["police_force"]).astype(int).values,
        "severity_code": sev.values,
        "number_of_vehicles": pd.to_numeric(c["number_of_vehicles"]).values,
        "number_of_casualties": pd.to_numeric(c["number_of_casualties"]).values,
        "speed_limit": _code(c["speed_limit"]).values,
        "latitude": pd.to_numeric(c["latitude"]).values,
        "longitude": pd.to_numeric(c["longitude"]).values,
    })
    f["day_name"] = f["day_of_week"].map({1: "Sunday", 2: "Monday", 3: "Tuesday", 4: "Wednesday",
                                          5: "Thursday", 6: "Friday", 7: "Saturday"})
    f["is_weekend"] = f["day_of_week"].isin([1, 7]).map({True: "Y", False: "N"})
    f["police_force"] = f["police_force_code"].map(lab["police_force"])
    f["local_authority"] = c["local_authority_ons_district"].map(lab["local_authority_ons_district"]).fillna("Unknown").values
    f["collision_severity"] = f["severity_code"].map(lab["collision_severity"])
    unk = "Unknown / missing"
    for col, field, src in [
        ("road_type", "road_type", "road_type"),
        ("light_condition", "light_conditions", "light_conditions"),
        ("weather", "weather_conditions", "weather_conditions"),
        ("road_surface", "road_surface_conditions", "road_surface_conditions"),
        ("urban_rural", "urban_or_rural_area", "urban_or_rural_area"),
        ("junction_detail", "junction_detail", "junction_detail"),
        ("carriageway_hazard", "carriageway_hazards", "carriageway_hazards"),
        ("special_conditions", "special_conditions_at_site", "special_conditions_at_site"),
    ]:
        f[col] = _code(c[src]).map(lab[field]).fillna(unk).values
    f["is_dark"] = _code(c["light_conditions"]).map(lambda x: None if pd.isna(x) else ("N" if x == 1 else "Y")).values
    return f


def vehicle_facts() -> pd.DataFrame:
    if oracle_available():
        return query("SELECT * FROM v_ai_vehicle_involvement")
    lab = labels()
    c, v, _ = load_raw_clean()
    sev = c.set_index("collision_index")["collision_severity"].astype(int).map(lab["collision_severity"])
    df = pd.DataFrame({
        "collision_index": v["collision_index"],
        "vehicle_type": _code(v["vehicle_type"]).map(lab["vehicle_type"]).fillna("Unknown / missing"),
        "manoeuvre": _code(v["vehicle_manoeuvre"]).map(lab["vehicle_manoeuvre"]).fillna("Unknown / missing"),
        "collision_severity": v["collision_index"].map(sev),
    })
    g = (df.groupby(["vehicle_type", "manoeuvre", "collision_severity"])
           .agg(vehicles_involved=("collision_index", "size"), collisions=("collision_index", "nunique"))
           .reset_index())
    return g


def casualty_facts() -> pd.DataFrame:
    if oracle_available():
        return query("SELECT * FROM v_ai_casualty_summary")
    lab = labels()
    _, _, k = load_raw_clean()
    df = pd.DataFrame({
        "casualty_severity": _code(k["casualty_severity"]).astype(int).map(lab["casualty_severity"]),
        "casualty_class": _code(k["casualty_class"]).map(lab["casualty_class"]).fillna("Unknown / missing"),
        "casualty_type": _code(k["casualty_type"]).map(lab["casualty_type"]).fillna("Unknown / missing"),
        "age_band": _code(k["age_band_of_casualty"]).map(lab["age_band_of_casualty"]).fillna("Unknown / missing"),
    })
    return df.groupby(list(df.columns)).size().rename("casualties").reset_index()
