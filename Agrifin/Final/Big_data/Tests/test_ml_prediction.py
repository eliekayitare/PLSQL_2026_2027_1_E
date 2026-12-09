import sys
import unittest
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from eda_ml.ml_prediction import forecast_maize_prices


class ForecastMaizePricesTests(unittest.TestCase):
    def setUp(self) -> None:
        months = pd.date_range("2000-01-01", periods=72, freq="MS")
        values = [
            180 + index * 1.4 + 12 * np.sin(2 * np.pi * month.month / 12)
            for index, month in enumerate(months)
        ]
        self.monthly_prices = pd.DataFrame(
            {"month": months, "median_price_rwf": values}
        )

    def test_compares_three_models_and_forecasts_q1_2027(self) -> None:
        results = forecast_maize_prices(self.monthly_prices)

        self.assertEqual(
            set(results["metrics"]["model_name"]),
            {"Naive-last-value", "Linear Regression", "Random Forest"},
        )
        self.assertEqual(len(results["holdout_predictions"]["month"].unique()), 15)
        self.assertEqual(len(results["forecasts"]), 9)
        self.assertEqual(
            set(results["forecasts"]["forecast_month"]),
            {
                pd.Timestamp("2027-01-01").date(),
                pd.Timestamp("2027-02-01").date(),
                pd.Timestamp("2027-03-01").date(),
            },
        )
        self.assertTrue((results["forecasts"]["predicted_price_rwf"] > 0).all())
        self.assertTrue(np.isfinite(results["metrics"]["holdout_mae_rwf"]).all())

    def test_rejects_duplicate_calendar_months(self) -> None:
        duplicated = pd.concat(
            [self.monthly_prices, self.monthly_prices.iloc[[0]]],
            ignore_index=True,
        )

        with self.assertRaisesRegex(ValueError, "one row per calendar month"):
            forecast_maize_prices(duplicated)

    def test_rejects_forecast_months_not_after_training_data(self) -> None:
        with self.assertRaisesRegex(ValueError, "later than the training data"):
            forecast_maize_prices(
                self.monthly_prices,
                forecast_months=("2005-12", "2006-01"),
            )


if __name__ == "__main__":
    unittest.main()
