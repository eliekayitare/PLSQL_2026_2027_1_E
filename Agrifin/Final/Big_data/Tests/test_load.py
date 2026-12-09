import json
import sys
import unittest
from datetime import date
from decimal import Decimal
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from etl.load import (
    _serialize_price_batch,
    _serialize_raw_batch,
    _serialize_raw_market_batch,
)


class SerializePriceBatchTests(unittest.TestCase):
    def test_preserves_decimal_text_and_date_in_json_payload(self) -> None:
        batch = pd.DataFrame(
            [
                {
                    "source_row_id": 2,
                    "market_id": 1076,
                    "commodity_id": 83,
                    "price_date": date(2000, 1, 15),
                    "price_rwf": Decimal("206.11"),
                    "price_usd": Decimal("0.6000"),
                    "price_flag": "actual",
                    "price_type": "Retail",
                }
            ]
        )

        payload = json.loads(_serialize_price_batch(batch))

        self.assertEqual(payload[0]["price_rwf"], "206.11")
        self.assertEqual(payload[0]["price_usd"], "0.6000")
        self.assertEqual(payload[0]["price_date"], "2000-01-15")
        self.assertEqual(payload[0]["source_row_id"], 2)

    def test_rejects_float_prices_to_protect_decimal_precision(self) -> None:
        batch = pd.DataFrame(
            [
                {
                    "source_row_id": 2,
                    "market_id": 1076,
                    "commodity_id": 83,
                    "price_date": date(2000, 1, 15),
                    "price_rwf": 206.11,
                    "price_usd": None,
                    "price_flag": "actual",
                    "price_type": "Retail",
                }
            ]
        )

        with self.assertRaisesRegex(TypeError, "must be Decimal"):
            _serialize_price_batch(batch)


class SerializeRawBatchTests(unittest.TestCase):
    def test_preserves_source_fields_as_text(self) -> None:
        batch = pd.DataFrame(
            [
                {
                    "source_file_name": "wfp.csv",
                    "source_file_hash": "a" * 64,
                    "source_row_id": 2,
                    "raw_date": "2000-01-15",
                    "raw_admin1": "Kigali City",
                    "raw_admin2": "Nyarugenge",
                    "raw_market": "Kigali",
                    "raw_market_id": "001076",
                    "raw_latitude": "-1.95",
                    "raw_longitude": "30.06",
                    "raw_category": "cereals and tubers",
                    "raw_commodity": "Potatoes",
                    "raw_commodity_id": "083",
                    "raw_unit": "KG",
                    "raw_priceflag": "actual",
                    "raw_pricetype": "Retail",
                    "raw_currency": "RWF",
                    "raw_price": "1685.00",
                    "raw_usdprice": "4.90",
                }
            ]
        )

        record = _serialize_raw_batch(batch)[0]

        self.assertEqual(record["source_row_id"], 2)
        self.assertEqual(record["raw_market_id"], "001076")
        self.assertEqual(record["raw_commodity_id"], "083")
        self.assertEqual(record["raw_price"], "1685.00")

    def test_preserves_market_registry_values_as_text(self) -> None:
        batch = pd.DataFrame(
            [
                {
                    "source_file_name": "wfp_markets.csv",
                    "source_file_hash": "b" * 64,
                    "source_row_id": 2,
                    "raw_market_id": "001045",
                    "raw_market": "Birambo",
                    "raw_countryiso3": "RWA",
                    "raw_admin1": "Western Province",
                    "raw_admin2": "Rutsiro",
                    "raw_latitude": "-1.92",
                    "raw_longitude": "29.45",
                }
            ]
        )

        record = _serialize_raw_market_batch(batch)[0]

        self.assertEqual(record["source_row_id"], 2)
        self.assertEqual(record["raw_market_id"], "001045")
        self.assertEqual(record["raw_longitude"], "29.45")


if __name__ == "__main__":
    unittest.main()
