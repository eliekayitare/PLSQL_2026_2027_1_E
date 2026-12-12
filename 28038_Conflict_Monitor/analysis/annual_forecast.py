"""Annual incident forecasting using only GED 26.1 through 2025.

Evaluate both models on the same rolling origins and 2-, 3-, and 4-year
horizons. Moving averages are recursively extended with predictions, never
with fabricated observations for 2026. This is an aggregate, historical-data
projection and not current intelligence or a prediction of specific attacks.
"""
from pathlib import Path
import pandas as pd

DATA_CUTOFF = 2025
HORIZONS = (2, 3, 4)
ORIGINS = range(2005, 2022)


def annual_counts(path):
    events = pd.read_csv(path, usecols=['event_year'])
    years = pd.to_numeric(events['event_year'], errors='raise')
    if years.isna().any() or not years.between(1989, DATA_CUTOFF).all():
        raise ValueError('Event years must be present and between 1989 and 2025.')
    return years.astype(int).value_counts().reindex(range(1989, DATA_CUTOFF + 1), fill_value=0).sort_index()


def predict(history, horizon, method):
    values = [float(x) for x in history]
    if len(values) < 3 or horizon < 1:
        raise ValueError('At least three annual observations and a positive horizon are required.')
    for _ in range(horizon):
        if method == 'previous_year':
            value = values[-1]
        elif method == 'three_year_average':
            value = sum(values[-3:]) / 3
        else:
            raise ValueError('Unknown forecasting method.')
        values.append(value)
    return values[-1]


def evaluate(series):
    rows = []
    for origin in ORIGINS:
        training = series.loc[:origin]
        for horizon in HORIZONS:
            target = origin + horizon
            for method in ('previous_year', 'three_year_average'):
                estimate = predict(training, horizon, method)
                actual = float(series.loc[target])
                rows.append({'origin': origin, 'target': target, 'horizon': horizon,
                             'method': method, 'actual': actual, 'estimate': estimate,
                             'absolute_error': abs(estimate - actual),
                             'squared_error': (estimate - actual) ** 2})
    evaluation = pd.DataFrame(rows)
    scores = evaluation.groupby('method').agg(MAE=('absolute_error', 'mean'),
                                               mean_squared_error=('squared_error', 'mean'))
    scores['RMSE'] = scores.pop('mean_squared_error') ** 0.5
    return evaluation, scores


def make_forecast(series):
    evaluation, scores = evaluate(series)
    # Stable tie break; no 2026 actuals are inserted or assumed.
    winner = min(('previous_year', 'three_year_average'), key=lambda method: scores.loc[method, 'MAE'])
    forecast = pd.DataFrame([{'year': DATA_CUTOFF + horizon,
                              'horizon': horizon,
                              'estimated_events': predict(series, horizon, winner)}
                             for horizon in HORIZONS])
    return evaluation, scores, winner, forecast


if __name__ == '__main__':
    data = Path(__file__).resolve().parent.parent / 'data' / 'ged_east_africa_singleline.csv'
    series = annual_counts(data)
    evaluation, scores, winner, forecast = make_forecast(series)
    print('Forecast uses only historical data through 2025; 2026 is unobserved.')
    print('Historical rolling-origin evaluation, horizons 2, 3, 4 years:')
    print(scores.round(2).to_string())
    print('Selected by overall MAE:', winner)
    print(forecast.round({'estimated_events': 1}).to_string(index=False))
