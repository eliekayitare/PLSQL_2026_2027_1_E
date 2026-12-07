import json
import sys
import unittest
from datetime import date
from decimal import Decimal
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from load import _serialize_price_batch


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


if __name__ == "__main__":
    unittest.main()
