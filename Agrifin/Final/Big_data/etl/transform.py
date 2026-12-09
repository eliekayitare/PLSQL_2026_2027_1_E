import hashlib
from decimal import Decimal, InvalidOperation
from pathlib import Path

import pandas as pd

DATA_DIR = Path(__file__).resolve().parents[4] / "Data_Set"
DEFAULT_CSV_PATH = DATA_DIR / "wfp_food_prices_rwa.csv"
DEFAULT_MARKETS_CSV_PATH = DATA_DIR / "wfp_markets_rwa.csv"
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

REQUIRED_MARKET_COLUMNS = {
    "market_id",
    "market",
    "countryiso3",
    "admin1",
    "admin2",
    "latitude",
    "longitude",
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
    markets_csv_path: str | Path = DEFAULT_MARKETS_CSV_PATH,
) -> dict[str, pd.DataFrame]:
    """Preserve both WFP source files and return normalized table representations."""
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

    markets_path = Path(markets_csv_path)
    raw_markets = pd.read_csv(
        markets_path, encoding="utf-8", dtype="string", keep_default_na=False
    )
    missing_market_columns = REQUIRED_MARKET_COLUMNS - set(raw_markets.columns)
    if missing_market_columns:
        raise ValueError(
            "Markets CSV is missing required columns: "
            + ", ".join(sorted(missing_market_columns))
        )
    if raw_markets.empty:
        raise ValueError("The WFP markets CSV contains no data rows.")

    raw_markets["_source_row_id"] = range(2, len(raw_markets) + 2)
    country_codes = _clean_text(raw_markets, "countryiso3").str.upper()
    if not country_codes.eq("RWA").all():
        unexpected = sorted(country_codes.loc[~country_codes.eq("RWA")].unique())
        raise ValueError(f"Only Rwanda markets are supported; found: {unexpected}")

    market_source = pd.DataFrame(
        {
            "_source_row_id": raw_markets["_source_row_id"],
            "market_id": _parse_integer_values(raw_markets, "market_id"),
            "market_name": _clean_text(raw_markets, "market"),
            "province_name": _clean_text(raw_markets, "admin1"),
            "district_name": _clean_text(raw_markets, "admin2"),
            "latitude": _parse_coordinate_values(
                raw_markets, "latitude", minimum=-90, maximum=90
            ),
            "longitude": _parse_coordinate_values(
                raw_markets, "longitude", minimum=-180, maximum=180
            ),
        }
    )
    if market_source["market_id"].duplicated().any():
        raise ValueError("The WFP markets CSV contains duplicate market_id values.")

    raw_market_rows = raw_markets.drop(columns=["_source_row_id"]).copy()
    raw_market_rows.insert(0, "source_row_id", raw_markets["_source_row_id"])
    raw_market_rows.insert(0, "source_file_name", markets_path.name)
    raw_market_rows.insert(1, "source_file_hash", _file_sha256(markets_path))
    raw_market_rows = raw_market_rows.rename(
        columns={
            "market_id": "raw_market_id",
            "market": "raw_market",
            "countryiso3": "raw_countryiso3",
            "admin1": "raw_admin1",
            "admin2": "raw_admin2",
            "latitude": "raw_latitude",
            "longitude": "raw_longitude",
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

    price_market_columns = [
        "market_id",
        "market_name",
        "district_name",
        "province_name",
        "latitude",
        "longitude",
    ]
    price_markets = base[price_market_columns].drop_duplicates()
    if price_markets["market_id"].duplicated().any():
        raise ValueError("A WFP market_id maps to conflicting market details.")
    registry_by_id = market_source.set_index("market_id")
    for market in price_markets.itertuples(index=False):
        if market.market_id not in registry_by_id.index:
            raise ValueError(
                f"Price data references market_id {market.market_id} missing "
                "from the WFP markets CSV."
            )
        registered = registry_by_id.loc[market.market_id]
        for column, price_value in (
            ("market_name", market.market_name),
            ("district_name", market.district_name),
            ("province_name", market.province_name),
        ):
            if str(registered[column]).strip() != str(price_value).strip():
                raise ValueError(
                    f"Market {market.market_id} has conflicting {column} values "
                    "between the WFP source files."
                )
        for column, price_value in (
            ("latitude", market.latitude),
            ("longitude", market.longitude),
        ):
            registry_value = registered[column]
            if pd.notna(registry_value) and pd.notna(price_value):
                if abs(float(registry_value) - float(price_value)) > 0.000001:
                    raise ValueError(
                        f"Market {market.market_id} has conflicting {column} "
                        "values between the WFP source files."
                    )

    market_columns = [
        "market_id",
        "market_name",
        "district_name",
        "province_name",
        "latitude",
        "longitude",
    ]
    markets = market_source[market_columns].copy()
    markets["market_id"] = markets["market_id"].astype("int64")
    markets = markets.sort_values("market_id").reset_index(drop=True)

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
        "wfp_raw_markets": raw_market_rows.reset_index(drop=True),
        "provinces": (
            pd.concat(
                [
                    base[["province_name"]],
                    market_source[["province_name"]],
                ],
                ignore_index=True,
            )
            .drop_duplicates()
            .sort_values("province_name")
            .reset_index(drop=True)
        ),
        "districts": (
            pd.concat(
                [
                    base[["district_name", "province_name"]],
                    market_source[["district_name", "province_name"]],
                ],
                ignore_index=True,
            )
            .drop_duplicates()
            .sort_values(["province_name", "district_name"])
            .reset_index(drop=True)
        ),
        "markets": markets,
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
