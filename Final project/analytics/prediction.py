
import pandas as pd
from sklearn.ensemble import RandomForestRegressor
from sklearn.linear_model import LinearRegression
from sklearn.metrics import mean_absolute_error

from database import get_connection



def get_appointment_history():
    """Retrieve historical appointment demand from Oracle."""

    connection = get_connection()

    if connection is None:
        raise Exception("Could not connect to the DQMS database.")

    try:
        query = """
            SELECT
                TRUNC(APPOINTMENT_DATE) AS APPOINTMENT_DAY,
                COUNT(*) AS APPOINTMENT_COUNT
            FROM APPOINTMENTS
            WHERE UPPER(APPOINTMENT_STATUS) <> 'CANCELLED'
              AND APPOINTMENT_DATE < TRUNC(SYSDATE) + 1
            GROUP BY TRUNC(APPOINTMENT_DATE)
            ORDER BY APPOINTMENT_DAY
        """

        # Retrieve appointment history.
        df = pd.read_sql(query, connection)

        # Retrieve today's date directly from Oracle.
        cursor = connection.cursor()
        cursor.execute("SELECT TRUNC(SYSDATE) FROM DUAL")
        today = pd.Timestamp(cursor.fetchone()[0])
        cursor.close()

    finally:
        connection.close()

    if df.empty:
        raise Exception("No historical appointment records found.")

    df["APPOINTMENT_DAY"] = pd.to_datetime(df["APPOINTMENT_DAY"])

    df = df.set_index("APPOINTMENT_DAY").sort_index()

    # Include every calendar day through today.
    all_days = pd.date_range(
        start=df.index.min(),
        end=today,
        freq="D"
    )

    df = df.reindex(all_days, fill_value=0)

    return df["APPOINTMENT_COUNT"].astype(float)


def create_features(series):
    """Create time-based and historical demand features."""

    features = pd.DataFrame(index=series.index)

    features["day_of_week"] = series.index.dayofweek
    features["day"] = series.index.day
    features["month"] = series.index.month
    features["day_of_year"] = series.index.dayofyear

    features["lag_1"] = series.shift(1)
    features["lag_7"] = series.shift(7)

    features["rolling_mean_7"] = series.shift(1).rolling(7).mean()
    features["rolling_mean_14"] = series.shift(1).rolling(14).mean()

    return features


def generate_appointment_forecast(forecast_days=7):

    history = get_appointment_history()

    if len(history) < 30:
        raise Exception(
            "At least 30 days of historical appointments are required."
        )

    features = create_features(history)

    dataset = features.copy()
    dataset["target"] = history

    dataset = dataset.dropna()

    X = dataset.drop(columns=["target"])
    y = dataset["target"]

    # Chronological test split: do not shuffle time-series data.
    split_index = int(len(dataset) * 0.8)

    X_train = X.iloc[:split_index]
    X_test = X.iloc[split_index:]

    y_train = y.iloc[:split_index]
    y_test = y.iloc[split_index:]

    if len(X_test) == 0:
        raise Exception("Not enough data for model evaluation.")

    # Evaluate a 7-day seasonal naive baseline.
    # Each day is predicted using the actual count from 7 days earlier.
    baseline_predictions = X_test["lag_7"]

    baseline_mae = mean_absolute_error(
        y_test,
        baseline_predictions
    )

    zero_day_percentage = round(
        float((y_test == 0).mean() * 100),
        2
    )
    
    # Define both prediction models.
    models = {
        "Random Forest Regressor": RandomForestRegressor(
            n_estimators=200,
            min_samples_leaf=2,
            random_state=42
        ),
        "Linear Regression": LinearRegression()
    }

    model_results = {
    "7-Day Seasonal Naive Baseline": round(
        float(baseline_mae), 2
        )
    }

    trained_models = {}

    # Evaluate both models using the same chronological test data.
    for model_name, current_model in models.items():

        current_model.fit(X_train, y_train)

        test_predictions = current_model.predict(X_test)

        mae = mean_absolute_error(y_test, test_predictions)

        model_results[model_name] = round(float(mae), 2)

        trained_models[model_name] = current_model

    # Train both models again using all available historical data.
    for current_model in trained_models.values():
        current_model.fit(X, y)

    # Generate future predictions separately for each model.
    all_forecasts = {}

    for model_name, current_model in trained_models.items():

        forecast_history = history.copy()
        future_predictions = []

        for _ in range(forecast_days):

            next_date = (
                forecast_history.index[-1] + pd.Timedelta(days=1)
            )

            feature_row = pd.DataFrame([{
                "day_of_week": next_date.dayofweek,
                "day": next_date.day,
                "month": next_date.month,
                "day_of_year": next_date.dayofyear,
                "lag_1": forecast_history.iloc[-1],
                "lag_7": forecast_history.iloc[-7],
                "rolling_mean_7": forecast_history.iloc[-7:].mean(),
                "rolling_mean_14": forecast_history.iloc[-14:].mean()
            }])

            prediction = max(
                0,
                float(current_model.predict(feature_row)[0])
            )

            rounded_prediction = round(prediction)

            future_predictions.append({
                "date": next_date.strftime("%Y-%m-%d"),
                "predicted_appointments": rounded_prediction
            })

            forecast_history.loc[next_date] = prediction

        all_forecasts[model_name] = future_predictions

    # Select the model with the lowest historical MAE.
    best_model = min(model_results, key=model_results.get)

    # Keep Random Forest as the existing primary forecast.
    rf_forecast = all_forecasts["Random Forest Regressor"]

    return {
        "model": "Random Forest Regressor",
        "best_model": best_model,
        "forecast_days": forecast_days,
        "historical_days": len(history),
        "test_days": len(y_test),
        "zero_appointment_days_percentage": zero_day_percentage,
        "mae": model_results["Random Forest Regressor"],
        "average_predicted_appointments": round(
            sum(item["predicted_appointments"] for item in rf_forecast)
            / forecast_days,
            2
        ),
        "comparison": [
            {
                "model": model_name,
                "mae": mae
            }
            for model_name, mae in model_results.items()
        ],
        "forecast": rf_forecast,
        "linear_forecast": all_forecasts["Linear Regression"]
    }
