import hashlib
from decimal import Decimal, InvalidOperation
from pathlib import Path

import pandas as pd

DATA_DIR = Path(__file__).resolve().parents[3] / "Data_Set"
DEFAULT_CSV_PATH = DATA_DIR / "wfp_food_prices_rwa.csv"
SCREENING_THRESHOLD_RWF = Decimal("1685")

REQUIRED_COLUMNS = {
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
}

UNIT_TYPES = {
    "KG": "WEIGHT",
    "L": "VOLUME",
    "SACK": "PACKAGE",
    "UNIT": "COUNT",
}


def _file_sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source_file:
        for chunk in iter(lambda: source_file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _clean_text(data: pd.DataFrame, column: str) -> pd.Series:
    values = data[column].str.strip().str.replace(r"\s+", " ", regex=True)
    missing = values.eq("")
    if missing.any():
        rows = data.loc[missing, "_source_row_id"].head(5).tolist()
        raise ValueError(f"{column} is blank on source CSV record(s): {rows}")
    return values


def _parse_integer_values(data: pd.DataFrame, column: str) -> pd.Series:
    parsed = []
    for row_id, value in zip(data["_source_row_id"], data[column]):
        try:
            number = Decimal(value)
        except InvalidOperation as error:
            raise ValueError(
                f"{column} is not an integer on source CSV record {row_id}."
            ) from error
        if not number.is_finite() or number != number.to_integral_value():
            raise ValueError(
                f"{column} is not an integer on source CSV record {row_id}."
            )
        parsed.append(int(number))
    return pd.Series(parsed, index=data.index, dtype="int64")


def _parse_decimal_values(
    data: pd.DataFrame,
    column: str,
    *,
    nullable: bool,
    minimum: Decimal,
) -> pd.Series:
    parsed = []
    for row_id, value in zip(data["_source_row_id"], data[column]):
        if value == "" and nullable:
            parsed.append(None)
            continue
        try:
            number = Decimal(value)
        except InvalidOperation as error:
            raise ValueError(
                f"{column} is not numeric on source CSV record {row_id}."
            ) from error
        if not number.is_finite() or number < minimum:
            raise ValueError(
                f"{column} is invalid on source CSV record {row_id}."
            )
        parsed.append(number)
    return pd.Series(parsed, index=data.index, dtype="object")


def _exceeds_screening_threshold(value: object) -> bool:
    if not isinstance(value, Decimal):
        raise TypeError("Transformed price values must be Decimal.")
    return value > SCREENING_THRESHOLD_RWF


def _parse_coordinate_values(
    data: pd.DataFrame, column: str, *, minimum: float, maximum: float
) -> pd.Series:
    parsed = []
    for row_id, value in zip(data["_source_row_id"], data[column]):
        if value == "":
            parsed.append(None)
            continue
        try:
            number = float(value)
        except ValueError as error:
            raise ValueError(
                f"{column} is not numeric on source CSV record {row_id}."
            ) from error
        if not pd.notna(number) or not minimum <= number <= maximum:
            raise ValueError(
                f"{column} is outside its valid range on source CSV record {row_id}."
            )
        parsed.append(number)
    return pd.Series(parsed, index=data.index, dtype="object")


def transform_wfp_csv(
    csv_path: str | Path = DEFAULT_CSV_PATH,
) -> dict[str, pd.DataFrame]:
    """Preserve raw source rows and return their normalized table representations."""
    source_path = Path(csv_path)
    raw = pd.read_csv(csv_path, encoding="utf-8", dtype="string", keep_default_na=False)
    missing_columns = REQUIRED_COLUMNS - set(raw.columns)
    if missing_columns:
        raise ValueError(
            f"CSV is missing required columns: {', '.join(sorted(missing_columns))}"
        )
    if raw.empty:
        raise ValueError("The WFP CSV contains no data rows.")

    raw["_source_row_id"] = range(2, len(raw) + 2)
    raw_prices = raw.drop(columns=["_source_row_id"]).copy()
    raw_prices.insert(0, "source_row_id", raw["_source_row_id"])
    raw_prices.insert(0, "source_file_name", source_path.name)
    raw_prices.insert(1, "source_file_hash", _file_sha256(source_path))
    raw_prices = raw_prices.rename(
        columns={
            "date": "raw_date",
            "admin1": "raw_admin1",
            "admin2": "raw_admin2",
            "market": "raw_market",
            "market_id": "raw_market_id",
            "latitude": "raw_latitude",
            "longitude": "raw_longitude",
            "category": "raw_category",
            "commodity": "raw_commodity",
            "commodity_id": "raw_commodity_id",
            "unit": "raw_unit",
            "priceflag": "raw_priceflag",
            "pricetype": "raw_pricetype",
            "currency": "raw_currency",
            "price": "raw_price",
            "usdprice": "raw_usdprice",
        }
    )

    currencies = _clean_text(raw, "currency").str.upper()
    if not currencies.eq("RWF").all():
        unexpected = sorted(currencies.loc[~currencies.eq("RWF")].unique().tolist())
        raise ValueError(f"Only RWF source prices are supported; found: {unexpected}")

    price_types = _clean_text(raw, "pricetype")
    invalid_price_types = sorted(
        set(price_types) - {"Retail", "Wholesale"}
    )
    if invalid_price_types:
        raise ValueError(f"Unsupported WFP price types: {invalid_price_types}")

    base = pd.DataFrame(
        {
            "_source_row_id": raw["_source_row_id"],
            "price_date": pd.to_datetime(
                _clean_text(raw, "date"), format="%Y-%m-%d", errors="raise"
            ).dt.date,
            "province_name": _clean_text(raw, "admin1"),
            "district_name": _clean_text(raw, "admin2"),
            "market_name": _clean_text(raw, "market"),
            "market_id": _parse_integer_values(raw, "market_id"),
            "latitude": _parse_coordinate_values(
                raw, "latitude", minimum=-90, maximum=90
            ),
            "longitude": _parse_coordinate_values(
                raw, "longitude", minimum=-180, maximum=180
            ),
            "category_name": _clean_text(raw, "category"),
            "commodity_name": _clean_text(raw, "commodity"),
            "commodity_id": _parse_integer_values(raw, "commodity_id"),
            "unit": _clean_text(raw, "unit"),
            "price_flag": _clean_text(raw, "priceflag"),
            "price_type": price_types,
            "price_rwf": _parse_decimal_values(
                raw, "price", nullable=False, minimum=Decimal("0.01")
            ),
            "price_usd": _parse_decimal_values(
                raw, "usdprice", nullable=True, minimum=Decimal("0")
            ),
        }
    )

    base["unit_type"] = (
        base["unit"].str.upper().map(UNIT_TYPES).fillna("OTHER")
    )
    base["is_non_comparable"] = base["unit"].str.casefold().eq("unit").map(
        {True: "Y", False: "N"}
    )

    market_columns = [
        "market_id",
        "market_name",
        "district_name",
        "province_name",
        "latitude",
        "longitude",
    ]
    markets = base[market_columns].drop_duplicates()
    if markets["market_id"].duplicated().any():
        raise ValueError("A WFP market_id maps to conflicting market details.")

    commodity_columns = [
        "commodity_id",
        "commodity_name",
        "category_name",
        "unit",
        "unit_type",
        "is_non_comparable",
    ]
    commodities = base[commodity_columns].drop_duplicates()
    if commodities["commodity_id"].duplicated().any():
        raise ValueError("A WFP commodity_id maps to conflicting commodity details.")

    screening_mask = (
        base["price_rwf"].map(_exceeds_screening_threshold)
        & base["is_non_comparable"].eq("N")
    )
    screening_rows = base.loc[screening_mask, ["_source_row_id"]].copy()
    screening_rows["price_id"] = None
    screening_rows["flag_reason"] = (
        "Screening flag: RWF price exceeds 1,685; observation retained."
    )

    return {
        "wfp_raw_prices": raw_prices.reset_index(drop=True),
        "provinces": (
            base[["province_name"]]
            .drop_duplicates()
            .sort_values("province_name")
            .reset_index(drop=True)
        ),
        "districts": (
            base[["district_name", "province_name"]]
            .drop_duplicates()
            .sort_values(["province_name", "district_name"])
            .reset_index(drop=True)
        ),
        "markets": markets.sort_values("market_id").reset_index(drop=True),
        "commodity_categories": (
            base[["category_name"]]
            .drop_duplicates()
            .sort_values("category_name")
            .reset_index(drop=True)
        ),
        "commodities": commodities.sort_values("commodity_id").reset_index(drop=True),
        "food_prices": (
            base[
                [
                    "_source_row_id",
                    "market_id",
                    "commodity_id",
                    "price_date",
                    "price_rwf",
                    "price_usd",
                    "price_flag",
                    "price_type",
                ]
            ]
            .rename(columns={"_source_row_id": "source_row_id"})
            .reset_index(drop=True)
        ),
        "price_outliers_log": (
            screening_rows[["price_id", "_source_row_id", "flag_reason"]]
            .rename(columns={"_source_row_id": "source_row_id"})
            .reset_index(drop=True)
        ),
    }


def main() -> None:
    transformed = transform_wfp_csv()
    print("WFP transformation summary:")
    for table_name, frame in transformed.items():
        print(f"  {table_name}: {len(frame):,} rows")
    print(
        "Screening flags are non-destructive; all source price observations "
        "remain in food_prices."
    )


if __name__ == "__main__":
    main()
