import csv
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from etl.transform import transform_wfp_csv

CSV_COLUMNS = [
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
]
MARKET_CSV_COLUMNS = [
    "market_id",
    "market",
    "countryiso3",
    "admin1",
    "admin2",
    "latitude",
    "longitude",
]


class TransformWfpCsvTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp_dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp_dir.cleanup)
        self.csv_path = Path(self.temp_dir.name) / "wfp_test.csv"
        self.markets_csv_path = Path(self.temp_dir.name) / "wfp_markets_test.csv"
        rows = [
            [
                "2000-01-15", "Kigali City", "Nyarugenge", "Kigali", "1076",
                "-1.95", "30.06", "cereals and tubers", "Potatoes", "83",
                "KG", "actual", "Retail", "RWF", "1685", "4.90",
            ],
            [
                "2000-02-15", "Kigali City", "Nyarugenge", "Kigali", "1076",
                "-1.95", "30.06", "cereals and tubers", "Potatoes (Irish)", "148",
                "KG", "actual", "Retail", "RWF", "1685.01", "4.91",
            ],
            [
                "2000-03-15", "Kigali City", "Nyarugenge", "Kigali", "1076",
                "-1.95", "30.06", "livestock", "Livestock (cattle)", "287",
                "Unit", "actual", "Retail", "RWF", "300000", "900",
            ],
            [
                "2000-04-15", "Kigali City", "Nyarugenge", "Kigali", "1076",
                "-1.95", "30.06", "non-food", "Charcoal", "446",
                "Sack", "aggregate", "Wholesale", "RWF", "2000", "6",
            ],
        ]
        with self.csv_path.open("w", newline="", encoding="utf-8") as csv_file:
            writer = csv.writer(csv_file)
            writer.writerow(CSV_COLUMNS)
            writer.writerows(rows)
        with self.markets_csv_path.open(
            "w", newline="", encoding="utf-8"
        ) as csv_file:
            writer = csv.writer(csv_file)
            writer.writerow(MARKET_CSV_COLUMNS)
            writer.writerow(
                ["1076", "Kigali", "RWA", "Kigali City", "Nyarugenge", "-1.95", "30.06"]
            )

    def test_preserves_rows_and_wfp_commodity_names(self) -> None:
        result = transform_wfp_csv(self.csv_path, self.markets_csv_path)

        self.assertEqual(len(result["food_prices"]), 4)
        self.assertEqual(
            result["food_prices"]["source_row_id"].tolist(), [2, 3, 4, 5]
        )
        names = result["commodities"].set_index("commodity_id")["commodity_name"]
        self.assertEqual(names.loc[83], "Potatoes")
        self.assertEqual(names.loc[148], "Potatoes (Irish)")

    def test_preserves_original_csv_values_in_raw_rows(self) -> None:
        raw_rows = transform_wfp_csv(
            self.csv_path, self.markets_csv_path
        )["wfp_raw_prices"]

        self.assertEqual(len(raw_rows), 4)
        self.assertEqual(raw_rows.loc[0, "source_file_name"], "wfp_test.csv")
        self.assertEqual(len(raw_rows.loc[0, "source_file_hash"]), 64)
        self.assertEqual(raw_rows.loc[0, "source_row_id"], 2)
        self.assertEqual(raw_rows.loc[0, "raw_date"], "2000-01-15")
        self.assertEqual(raw_rows.loc[0, "raw_market_id"], "1076")
        self.assertEqual(raw_rows.loc[0, "raw_price"], "1685")

    def test_uses_markets_directory_as_full_market_dimension(self) -> None:
        result = transform_wfp_csv(self.csv_path, self.markets_csv_path)

        self.assertEqual(len(result["markets"]), 1)
        self.assertEqual(result["markets"].loc[0, "market_id"], 1076)
        self.assertEqual(len(result["wfp_raw_markets"]), 1)
        self.assertEqual(
            result["wfp_raw_markets"].loc[0, "raw_countryiso3"], "RWA"
        )

    def test_classifies_units_and_marks_count_prices_non_comparable(self) -> None:
        result = transform_wfp_csv(self.csv_path, self.markets_csv_path)

        commodities = result["commodities"].set_index("commodity_id")
        self.assertEqual(commodities.loc[287, "unit_type"], "COUNT")
        self.assertEqual(commodities.loc[287, "is_non_comparable"], "Y")
        self.assertEqual(commodities.loc[446, "unit_type"], "PACKAGE")
        self.assertEqual(commodities.loc[446, "is_non_comparable"], "N")

    def test_threshold_is_non_destructive_and_excludes_count_unit_rows(self) -> None:
        result = transform_wfp_csv(self.csv_path, self.markets_csv_path)

        flags = result["price_outliers_log"]
        self.assertEqual(flags["source_row_id"].tolist(), [3, 5])
        self.assertTrue(flags["price_id"].isna().all())
        self.assertTrue(result["food_prices"]["price_rwf"].map(lambda p: p > 0).all())

    def test_transforms_dates_to_python_date_values(self) -> None:
        result = transform_wfp_csv(self.csv_path, self.markets_csv_path)

        self.assertEqual(result["food_prices"].loc[0, "price_date"], date(2000, 1, 15))

    def test_quarantines_invalid_price_row_and_preserves_raw_snapshot(self) -> None:
        with self.csv_path.open(encoding="utf-8") as csv_file:
            rows = list(csv.DictReader(csv_file))
        rows[1]["price"] = "not-a-price"
        with self.csv_path.open("w", newline="", encoding="utf-8") as csv_file:
            writer = csv.DictWriter(csv_file, fieldnames=CSV_COLUMNS)
            writer.writeheader()
            writer.writerows(rows)

        result = transform_wfp_csv(self.csv_path, self.markets_csv_path)

        self.assertEqual(len(result["food_prices"]), 3)
        self.assertEqual(len(result["wfp_raw_prices"]), 4)
        self.assertEqual(
            result["transform_errors"][
                ["source_type", "source_row_id"]
            ].to_dict("records"),
            [{"source_type": "PRICE", "source_row_id": 3}],
        )
        self.assertIn("price is not numeric", result["transform_errors"].loc[0, "error_reason"])

    def test_quarantines_invalid_market_registry_row_without_losing_valid_prices(self) -> None:
        with self.markets_csv_path.open("a", newline="", encoding="utf-8") as csv_file:
            writer = csv.writer(csv_file)
            writer.writerow(
                ["not-an-id", "Bad Market", "RWA", "Kigali City", "Nyarugenge", "", ""]
            )

        result = transform_wfp_csv(self.csv_path, self.markets_csv_path)

        self.assertEqual(len(result["food_prices"]), 4)
        self.assertEqual(len(result["wfp_raw_markets"]), 2)
        self.assertEqual(
            result["transform_errors"][
                ["source_type", "source_row_id"]
            ].to_dict("records"),
            [{"source_type": "MARKET", "source_row_id": 3}],
        )


if __name__ == "__main__":
    unittest.main()
