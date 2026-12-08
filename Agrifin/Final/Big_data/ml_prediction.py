"""Maize monthly-price model comparison and Oracle forecast persistence."""

from datetime import date, datetime
from decimal import Decimal

import numpy as np
import oracledb
import pandas as pd
from sklearn.ensemble import RandomForestRegressor
from sklearn.linear_model import LinearRegression

_COMMODITY_ID = 51
_MODEL_NAMES = ("Naive-last-value", "Linear Regression", "Random Forest")
_PREDICTION_MERGE = """
MERGE INTO maize_price_predictions target
USING (
    SELECT
        :forecast_month AS forecast_month,
        :commodity_id AS commodity_id,
        :model_name AS model_name,
        :predicted_price_rwf AS predicted_price_rwf,
        :training_end_month AS training_end_month,
        :holdout_mae_rwf AS holdout_mae_rwf,
        :holdout_rmse_rwf AS holdout_rmse_rwf,
        :holdout_mape_pct AS holdout_mape_pct,
        :holdout_observations AS holdout_observations
    FROM dual
) source
ON (
    target.forecast_month = source.forecast_month
    AND target.commodity_id = source.commodity_id
    AND target.model_name = source.model_name
    AND target.training_end_month = source.training_end_month
)
WHEN MATCHED THEN UPDATE SET
    target.predicted_price_rwf = source.predicted_price_rwf,
    target.holdout_mae_rwf = source.holdout_mae_rwf,
    target.holdout_rmse_rwf = source.holdout_rmse_rwf,
    target.holdout_mape_pct = source.holdout_mape_pct,
    target.holdout_observations = source.holdout_observations,
    target.generated_at = SYSTIMESTAMP
WHEN NOT MATCHED THEN
    INSERT (
        forecast_month,
        commodity_id,
        model_name,
        predicted_price_rwf,
        training_end_month,
        holdout_mae_rwf,
        holdout_rmse_rwf,
        holdout_mape_pct,
        holdout_observations
    )
    VALUES (
        source.forecast_month,
        source.commodity_id,
        source.model_name,
        source.predicted_price_rwf,
        source.training_end_month,
        source.holdout_mae_rwf,
        source.holdout_rmse_rwf,
        source.holdout_mape_pct,
        source.holdout_observations
    )
"""


def _validate_monthly_prices(monthly_prices: pd.DataFrame) -> pd.DataFrame:
    required = {"month", "median_price_rwf"}
    missing = required - set(monthly_prices.columns)
    if missing:
        raise ValueError(f"Monthly maize data is missing columns: {sorted(missing)}")
    if len(monthly_prices) < 24:
        raise ValueError("At least 24 monthly observations are required for evaluation.")

    data = monthly_prices[["month", "median_price_rwf"]].copy()
    data["month"] = pd.to_datetime(data["month"], errors="raise").dt.to_period("M")
    data["median_price_rwf"] = pd.to_numeric(
        data["median_price_rwf"], errors="raise"
    )
    if data["month"].duplicated().any():
        raise ValueError("Monthly maize data must have one row per calendar month.")
    if data["median_price_rwf"].isna().any() or (
        data["median_price_rwf"] <= 0
    ).any():
        raise ValueError("Monthly maize medians must be present and positive.")
    return data.sort_values("month").reset_index(drop=True)


def _features(months: pd.Series) -> pd.DataFrame:
    month_periods = pd.PeriodIndex(months, freq="M")
    month_number = month_periods.month.to_numpy()
    time_index = (
        (month_periods.year.to_numpy() - 2000) * 12 + month_number - 1
    )
    angle = 2 * np.pi * (month_number - 1) / 12
    return pd.DataFrame(
        {
            "time_index": time_index,
            "month_sin": np.sin(angle),
            "month_cos": np.cos(angle),
        }
    )


def _metrics(actual: np.ndarray, predicted: np.ndarray) -> dict[str, float]:
    errors = predicted - actual
    return {
        "holdout_mae_rwf": float(np.mean(np.abs(errors))),
        "holdout_rmse_rwf": float(np.sqrt(np.mean(np.square(errors)))),
        "holdout_mape_pct": float(
            np.mean(np.abs(errors) / actual) * 100
        ),
    }


def forecast_maize_prices(
    monthly_prices: pd.DataFrame,
    *,
    forecast_months: tuple[str, ...] = ("2027-01", "2027-02", "2027-03"),
    test_fraction: float = 0.2,
) -> dict[str, pd.DataFrame | date]:
    """Compare models with a chronological holdout and forecast Q1 2027."""
    if not 0 < test_fraction < 0.5:
        raise ValueError("test_fraction must be greater than 0 and less than 0.5.")
    data = _validate_monthly_prices(monthly_prices)
    split_index = int(len(data) * (1 - test_fraction))
    if split_index < 12 or split_index >= len(data):
        raise ValueError("The chronological holdout leaves too few training rows.")

    train = data.iloc[:split_index]
    test = data.iloc[split_index:]
    train_values = train["median_price_rwf"].to_numpy(dtype=float)
    test_values = test["median_price_rwf"].to_numpy(dtype=float)

    train_features = _features(train["month"])
    test_features = _features(test["month"])
    models = {
        "Linear Regression": LinearRegression().fit(
            train_features, np.log(train_values)
        ),
        "Random Forest": RandomForestRegressor(
            n_estimators=300,
            min_samples_leaf=5,
            random_state=42,
            n_jobs=-1,
        ).fit(train_features, np.log(train_values)),
    }

    evaluation_predictions = {
        "Naive-last-value": np.full(len(test), train_values[-1]),
        **{
            name: np.exp(model.predict(test_features))
            for name, model in models.items()
        },
    }
    metric_rows = []
    holdout_prediction_rows = []
    for model_name in _MODEL_NAMES:
        predictions = evaluation_predictions[model_name]
        model_metrics = _metrics(test_values, predictions)
        metric_rows.append(
            {
                "model_name": model_name,
                **model_metrics,
                "holdout_observations": len(test),
            }
        )
        holdout_prediction_rows.extend(
            {
                "month": month.start_time,
                "model_name": model_name,
                "actual_price_rwf": float(actual),
                "predicted_price_rwf": float(predicted),
            }
            for month, actual, predicted in zip(
                test["month"], test_values, predictions
            )
        )

    future_periods = pd.PeriodIndex(forecast_months, freq="M")
    if len(future_periods) == 0 or future_periods.duplicated().any():
        raise ValueError("Forecast months must be a non-empty list of unique months.")
    if not (future_periods > data["month"].max()).all():
        raise ValueError("Every forecast month must be later than the training data.")

    future_features = _features(pd.Series(future_periods))
    latest_value = float(data["median_price_rwf"].iloc[-1])
    all_features = _features(data["month"])
    all_values = data["median_price_rwf"].to_numpy(dtype=float)
    full_models = {
        "Linear Regression": LinearRegression().fit(
            all_features, np.log(all_values)
        ),
        "Random Forest": RandomForestRegressor(
            n_estimators=300,
            min_samples_leaf=5,
            random_state=42,
            n_jobs=-1,
        ).fit(all_features, np.log(all_values)),
    }
    forecasts = {
        "Naive-last-value": np.full(len(future_periods), latest_value),
        **{
            name: np.exp(model.predict(future_features))
            for name, model in full_models.items()
        },
    }
    forecast_rows = [
        {
            "forecast_month": period.start_time.date(),
            "model_name": model_name,
            "predicted_price_rwf": float(value),
        }
        for model_name, values in forecasts.items()
        for period, value in zip(future_periods, values)
    ]

    return {
        "metrics": pd.DataFrame(metric_rows).sort_values(
            "holdout_mae_rwf"
        ).reset_index(drop=True),
        "holdout_predictions": pd.DataFrame(holdout_prediction_rows),
        "forecasts": pd.DataFrame(forecast_rows),
        "training_end_month": data["month"].max().start_time.date(),
    }


def persist_maize_forecasts(
    connection: oracledb.Connection,
    results: dict[str, pd.DataFrame | date],
) -> int:
    """Upsert evaluated Q1 predictions, committing them as one transaction."""
    forecasts = results["forecasts"]
    metrics = results["metrics"]
    training_end_month = results["training_end_month"]
    if not isinstance(forecasts, pd.DataFrame) or not isinstance(
        metrics, pd.DataFrame
    ):
        raise TypeError("Forecast results must include metrics and forecasts DataFrames.")
    if not isinstance(training_end_month, date):
        raise TypeError("training_end_month must be a date.")
    if forecasts.empty:
        raise ValueError("There are no forecast rows to persist.")

    metrics_by_model = metrics.set_index("model_name")
    records = []
    for row in forecasts.itertuples(index=False):
        predicted_price = Decimal(str(row.predicted_price_rwf)).quantize(
            Decimal("0.01")
        )
        if predicted_price <= 0:
            raise ValueError("Forecast prices must be greater than zero.")
        model_metrics = metrics_by_model.loc[row.model_name]
        records.append(
            {
                "forecast_month": row.forecast_month,
                "commodity_id": _COMMODITY_ID,
                "model_name": row.model_name,
                "predicted_price_rwf": predicted_price,
                "training_end_month": training_end_month,
                "holdout_mae_rwf": Decimal(
                    str(model_metrics["holdout_mae_rwf"])
                ).quantize(Decimal("0.01")),
                "holdout_rmse_rwf": Decimal(
                    str(model_metrics["holdout_rmse_rwf"])
                ).quantize(Decimal("0.01")),
                "holdout_mape_pct": Decimal(
                    str(model_metrics["holdout_mape_pct"])
                ).quantize(Decimal("0.0001")),
                "holdout_observations": int(
                    model_metrics["holdout_observations"]
                ),
            }
        )

    try:
        with connection.cursor() as cursor:
            cursor.executemany(_PREDICTION_MERGE, records)
        connection.commit()
    except Exception:
        connection.rollback()
        raise
    return len(records)
