import unittest
import pandas as pd
import annual_forecast as forecast

class ForecastTests(unittest.TestCase):
    def test_recursive_average_does_not_use_future_actuals(self):
        self.assertAlmostEqual(forecast.predict([3, 6, 9], 2, 'three_year_average'), 7.0)
        self.assertEqual(forecast.predict([3, 6, 9], 4, 'previous_year'), 9.0)

    def test_rolling_origins_only_use_available_training_data(self):
        series = pd.Series({year: year - 1988 for year in range(1989, 2026)})
        evaluation, _, _, result = forecast.make_forecast(series)
        self.assertEqual(len(evaluation), 17 * 3 * 2)
        self.assertEqual(list(result.year), [2027, 2028, 2029])
        self.assertEqual(list(result.horizon), [2, 3, 4])
        self.assertTrue((evaluation.target == evaluation.origin + evaluation.horizon).all())
        changed = series.copy()
        changed.loc[2023:] = 999999
        changed_evaluation, _ = forecast.evaluate(changed)
        original = evaluation[(evaluation.origin == 2021) & (evaluation.horizon == 4) & (evaluation.method == 'three_year_average')].estimate.iloc[0]
        revised = changed_evaluation[(changed_evaluation.origin == 2021) & (changed_evaluation.horizon == 4) & (changed_evaluation.method == 'three_year_average')].estimate.iloc[0]
        self.assertEqual(original, revised)

if __name__ == '__main__': unittest.main()
