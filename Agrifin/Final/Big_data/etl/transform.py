import hashlib
import re
from datetime import datetime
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


def _clean_text_value(value: str, column: str, row_id: int) -> str:
    cleaned = re.sub(r"\s+", " ", value.strip())
    if not cleaned:
        raise ValueError(f"{column} is blank on source CSV record {row_id}.")
    return cleaned


def _parse_integer_value(value: str, column: str, row_id: int) -> int:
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
    return int(number)


def _parse_decimal_value(
    value: str,
    column: str,
    row_id: int,
    *,
    nullable: bool,
    minimum: Decimal,
) -> Decimal | None:
    if value == "" and nullable:
        return None
    try:
        number = Decimal(value)
    except InvalidOperation as error:
        raise ValueError(
            f"{column} is not numeric on source CSV record {row_id}."
        ) from error
    if not number.is_finite() or number < minimum:
        raise ValueError(f"{column} is invalid on source CSV record {row_id}.")
    return number


def _parse_coordinate_value(
    value: str,
    column: str,
    row_id: int,
    *,
    minimum: Decimal,
    maximum: Decimal,
) -> float | None:
    number = _parse_decimal_value(
        value,
        column,
        row_id,
        nullable=True,
        minimum=minimum,
    )
    if number is not None and number > maximum:
        raise ValueError(
            f"{column} is outside its valid range on source CSV record {row_id}."
        )
    return None if number is None else float(number)


def _exceeds_screening_threshold(value: object) -> bool:
    if not isinstance(value, Decimal):
        raise TypeError("Transformed price values must be Decimal.")
    return value > SCREENING_THRESHOLD_RWF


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

    source_hash = _file_sha256(source_path)
    raw["_source_row_id"] = range(2, len(raw) + 2)
    raw_prices = raw.drop(columns=["_source_row_id"]).copy()
    raw_prices.insert(0, "source_row_id", raw["_source_row_id"])
    raw_prices.insert(0, "source_file_name", source_path.name)
    raw_prices.insert(1, "source_file_hash", source_hash)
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

    markets_hash = _file_sha256(markets_path)
    raw_markets["_source_row_id"] = range(2, len(raw_markets) + 2)

    raw_market_rows = raw_markets.drop(columns=["_source_row_id"]).copy()
    raw_market_rows.insert(0, "source_row_id", raw_markets["_source_row_id"])
    raw_market_rows.insert(0, "source_file_name", markets_path.name)
    raw_market_rows.insert(1, "source_file_hash", markets_hash)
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

    transform_errors = []
    market_records = []
    market_columns = [
        "market_id",
        "market_name",
        "district_name",
        "province_name",
        "latitude",
        "longitude",
    ]

    for row_id, row in enumerate(raw_markets.to_dict("records"), start=2):
        try:
            country_code = _clean_text_value(row["countryiso3"], "countryiso3", row_id)
            if country_code.upper() != "RWA":
                raise ValueError(
                    f"Only Rwanda markets are supported on source CSV record {row_id}."
                )
            market_records.append(
                {
                    "_source_row_id": row_id,
                    "market_id": _parse_integer_value(
                        row["market_id"], "market_id", row_id
                    ),
                    "market_name": _clean_text_value(row["market"], "market", row_id),
                    "province_name": _clean_text_value(row["admin1"], "admin1", row_id),
                    "district_name": _clean_text_value(row["admin2"], "admin2", row_id),
                    "latitude": _parse_coordinate_value(
                        row["latitude"],
                        "latitude",
                        row_id,
                        minimum=Decimal("-90"),
                        maximum=Decimal("90"),
                    ),
                    "longitude": _parse_coordinate_value(
                        row["longitude"],
                        "longitude",
                        row_id,
                        minimum=Decimal("-180"),
                        maximum=Decimal("180"),
                    ),
                }
            )
        except ValueError as error:
            transform_errors.append(
                {
                    "source_type": "MARKET",
                    "source_file_name": markets_path.name,
                    "source_file_hash": markets_hash,
                    "source_row_id": row_id,
                    "error_reason": str(error)[:500],
                }
            )

    market_source = pd.DataFrame(market_records)
    if market_source.empty:
        raise ValueError("The WFP markets CSV has no valid Rwanda market rows.")

    duplicate_market_ids = set(
        market_source.loc[
            market_source["market_id"].duplicated(keep=False), "market_id"
        ].tolist()
    )
    if duplicate_market_ids:
        duplicate_rows = market_source.loc[
            market_source["market_id"].isin(duplicate_market_ids)
        ]
        for market in duplicate_rows.to_dict("records"):
            transform_errors.append(
                {
                    "source_type": "MARKET",
                    "source_file_name": markets_path.name,
                    "source_file_hash": markets_hash,
                    "source_row_id": int(market["_source_row_id"]),
                    "error_reason": (
                        f"Duplicate market_id {market['market_id']} in registry."
                    ),
                }
            )
        market_source = market_source.loc[
            ~market_source["market_id"].isin(duplicate_market_ids)
        ].copy()

    if market_source.empty:
        raise ValueError("The WFP markets CSV has no unique valid market rows.")
    registry_by_id = market_source.set_index("market_id")

    base_records = []
    for row_id, row in enumerate(raw.to_dict("records"), start=2):
        try:
            currency = _clean_text_value(row["currency"], "currency", row_id).upper()
            if currency != "RWF":
                raise ValueError(
                    f"Only RWF source prices are supported on source CSV record {row_id}."
                )
            price_type = _clean_text_value(row["pricetype"], "pricetype", row_id)
            if price_type not in {"Retail", "Wholesale"}:
                raise ValueError(
                    f"Unsupported WFP price type on source CSV record {row_id}: "
                    f"{price_type}."
                )

            market_id = _parse_integer_value(row["market_id"], "market_id", row_id)
            commodity_id = _parse_integer_value(
                row["commodity_id"], "commodity_id", row_id
            )
            if market_id <= 0 or commodity_id <= 0:
                raise ValueError(
                    f"market_id and commodity_id must be positive on source "
                    f"CSV record {row_id}."
                )
            if market_id not in registry_by_id.index:
                raise ValueError(
                    f"Price data references market_id {market_id} missing from "
                    "the valid WFP markets registry."
                )

            record = {
                "_source_row_id": row_id,
                "price_date": datetime.strptime(
                    _clean_text_value(row["date"], "date", row_id), "%Y-%m-%d"
                ).date(),
                "province_name": _clean_text_value(row["admin1"], "admin1", row_id),
                "district_name": _clean_text_value(row["admin2"], "admin2", row_id),
                "market_name": _clean_text_value(row["market"], "market", row_id),
                "market_id": market_id,
                "latitude": _parse_coordinate_value(
                    row["latitude"],
                    "latitude",
                    row_id,
                    minimum=Decimal("-90"),
                    maximum=Decimal("90"),
                ),
                "longitude": _parse_coordinate_value(
                    row["longitude"],
                    "longitude",
                    row_id,
                    minimum=Decimal("-180"),
                    maximum=Decimal("180"),
                ),
                "category_name": _clean_text_value(row["category"], "category", row_id),
                "commodity_name": _clean_text_value(
                    row["commodity"], "commodity", row_id
                ),
                "commodity_id": commodity_id,
                "unit": _clean_text_value(row["unit"], "unit", row_id),
                "price_flag": _clean_text_value(
                    row["priceflag"], "priceflag", row_id
                ),
                "price_type": price_type,
                "price_rwf": _parse_decimal_value(
                    row["price"],
                    "price",
                    row_id,
                    nullable=False,
                    minimum=Decimal("0.01"),
                ),
                "price_usd": _parse_decimal_value(
                    row["usdprice"],
                    "usdprice",
                    row_id,
                    nullable=True,
                    minimum=Decimal("0"),
                ),
            }

            registered = registry_by_id.loc[market_id]
            for column in ("market_name", "district_name", "province_name"):
                if record[column] != str(registered[column]).strip():
                    raise ValueError(
                        f"Market {market_id} has conflicting {column} values "
                        f"on source CSV record {row_id}."
                    )
            for column in ("latitude", "longitude"):
                registry_value = registered[column]
                price_value = record[column]
                if (
                    pd.notna(registry_value)
                    and price_value is not None
                    and abs(float(registry_value) - price_value) > 0.000001
                ):
                    raise ValueError(
                        f"Market {market_id} has conflicting {column} values "
                        f"on source CSV record {row_id}."
                    )
            base_records.append(record)
        except (ValueError, InvalidOperation) as error:
            transform_errors.append(
                {
                    "source_type": "PRICE",
                    "source_file_name": source_path.name,
                    "source_file_hash": source_hash,
                    "source_row_id": row_id,
                    "error_reason": str(error)[:500],
                }
            )

    commodity_keys = {}
    for record in base_records:
        commodity_keys.setdefault(record["commodity_id"], set()).add(
            (
                record["commodity_name"],
                record["category_name"],
                record["unit"],
            )
        )
    conflicting_commodity_ids = {
        commodity_id
        for commodity_id, keys in commodity_keys.items()
        if len(keys) > 1
    }
    if conflicting_commodity_ids:
        valid_records = []
        for record in base_records:
            if record["commodity_id"] in conflicting_commodity_ids:
                transform_errors.append(
                    {
                        "source_type": "PRICE",
                        "source_file_name": source_path.name,
                        "source_file_hash": source_hash,
                        "source_row_id": record["_source_row_id"],
                        "error_reason": (
                            "Conflicting commodity details for commodity_id "
                            f"{record['commodity_id']}."
                        ),
                    }
                )
            else:
                valid_records.append(record)
        base_records = valid_records

    base = pd.DataFrame(
        base_records,
        columns=[
            "_source_row_id",
            "price_date",
            "province_name",
            "district_name",
            "market_name",
            "market_id",
            "latitude",
            "longitude",
            "category_name",
            "commodity_name",
            "commodity_id",
            "unit",
            "price_flag",
            "price_type",
            "price_rwf",
            "price_usd",
        ],
    )

    base["unit_type"] = (
        base["unit"].str.upper().map(UNIT_TYPES).fillna("OTHER")
    )
    base["is_non_comparable"] = base["unit"].str.casefold().eq("unit").map(
        {True: "Y", False: "N"}
    )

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
        "transform_errors": pd.DataFrame(
            transform_errors,
            columns=[
                "source_type",
                "source_file_name",
                "source_file_hash",
                "source_row_id",
                "error_reason",
            ],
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
