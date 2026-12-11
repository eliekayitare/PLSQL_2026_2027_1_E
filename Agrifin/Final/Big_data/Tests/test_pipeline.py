import sys
import unittest
from datetime import date
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from etl.pipeline import _filter_newer_rows, _validate_tables


class FilterNewerRowsTests(unittest.TestCase):
    def test_keeps_only_later_prices_and_their_screening_flags(self) -> None:
        tables = {
            "wfp_raw_prices": pd.DataFrame(
                [{"source_row_id": 2, "raw_price": "1685.00"}]
            ),
            "wfp_raw_markets": pd.DataFrame(
                [{"source_row_id": 2, "raw_market": "Kigali"}]
            ),
            "food_prices": pd.DataFrame(
                [
                    {"source_row_id": 2, "price_date": date(2026, 1, 1)},
                    {"source_row_id": 3, "price_date": date(2026, 1, 2)},
                    {"source_row_id": 4, "price_date": date(2026, 1, 3)},
                ]
            ),
            "price_outliers_log": pd.DataFrame(
                [
                    {"source_row_id": 2, "flag_reason": "old"},
                    {"source_row_id": 4, "flag_reason": "new"},
                ]
            ),
        }

        result = _filter_newer_rows(tables, date(2026, 1, 2))

        self.assertEqual(result["food_prices"]["source_row_id"].tolist(), [4])
        self.assertEqual(
            result["price_outliers_log"]["source_row_id"].tolist(), [4]
        )
        self.assertEqual(result["wfp_raw_prices"]["source_row_id"].tolist(), [2])
        self.assertEqual(
            result["wfp_raw_markets"]["source_row_id"].tolist(), [2]
        )
        self.assertEqual(len(tables["food_prices"]), 3)

    def test_returns_empty_price_and_flag_frames_when_nothing_is_new(self) -> None:
        tables = {
            "food_prices": pd.DataFrame(
                [{"source_row_id": 2, "price_date": date(2026, 1, 2)}]
            ),
            "price_outliers_log": pd.DataFrame(
                [{"source_row_id": 2, "flag_reason": "same date"}]
            ),
        }

        result = _filter_newer_rows(tables, date(2026, 1, 2))

        self.assertTrue(result["food_prices"].empty)
        self.assertTrue(result["price_outliers_log"].empty)

    def test_all_invalid_price_rows_are_valid_when_quarantined(self) -> None:
        tables = {
            "provinces": pd.DataFrame(),
            "districts": pd.DataFrame(),
            "markets": pd.DataFrame(),
            "commodity_categories": pd.DataFrame(),
            "commodities": pd.DataFrame(),
            "wfp_raw_prices": pd.DataFrame([{"source_row_id": 2}]),
            "wfp_raw_markets": pd.DataFrame([{"source_row_id": 2}]),
            "food_prices": pd.DataFrame(),
            "price_outliers_log": pd.DataFrame(),
            "transform_errors": pd.DataFrame(
                [{"source_type": "PRICE", "source_row_id": 2}]
            ),
        }

        _validate_tables(tables)


if __name__ == "__main__":
    unittest.main()
