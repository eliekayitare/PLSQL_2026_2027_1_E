import oracledb
import pandas as pd
import numpy as np
import pickle
import matplotlib.pyplot as plt

from pathlib import Path
from getpass import getpass
from sklearn.ensemble import RandomForestRegressor
from sklearn.metrics import (
    mean_absolute_error,
    mean_squared_error,
    r2_score
)

BASE_DIR = Path(__file__).resolve().parents[1]

MODEL_DIR = BASE_DIR / "models"
OUTPUT_DIR = BASE_DIR / "data" / "predictions"

MODEL_DIR.mkdir(parents=True, exist_ok=True)
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

connection = oracledb.connect(
    user="KIVUGUARD",
    password=getpass("Database password: "),
    dsn="localhost:1521/XEPDB1"
)

cursor = connection.cursor()

print("Loading historical weather data...")

cursor.execute("""
    SELECT district_id,
           observation_time,
           wind_gusts_10m
    FROM historical_weather
    WHERE wind_gusts_10m IS NOT NULL
    ORDER BY district_id, observation_time
""")

df = pd.DataFrame(
    cursor.fetchall(),
    columns=[
        "district_id",
        "observation_time",
        "wind_gusts"
    ]
)

df["observation_time"] = pd.to_datetime(
    df["observation_time"]
)

df["wind_gusts"] = df["wind_gusts"].astype(float)

print("Historical records:", len(df))

# Create historical lag features

grouped = df.groupby("district_id")["wind_gusts"]

for lag in [1, 2, 3, 6, 12, 24]:
    df[f"lag_{lag}"] = grouped.shift(lag)

df["moving_average"] = grouped.transform(
    lambda x: x.shift(1).rolling(6).mean()
)

df["hour"] = df["observation_time"].dt.hour
df["month"] = df["observation_time"].dt.month

df = df.dropna().copy()

# Chronological training and testing

train = df[
    df["observation_time"] < "2025-01-01"
].copy()

test = df[
    df["observation_time"] >= "2025-01-01"
].copy()

features = [
    "district_id",
    "lag_1",
    "lag_2",
    "lag_3",
    "lag_6",
    "lag_12",
    "lag_24",
    "moving_average",
    "hour",
    "month"
]

X_train = train[features]
y_train = train["wind_gusts"]

X_test = test[features]
y_test = test["wind_gusts"]

print("Training records:", len(train))
print("Testing records:", len(test))

# MODEL 1: Moving Average

print("\nEvaluating Moving Average...")

ma_predictions = test["moving_average"].to_numpy()

# MODEL 2: Random Forest

print("Training Random Forest...")

model = RandomForestRegressor(
    n_estimators=50,
    max_depth=12,
    min_samples_leaf=5,
    random_state=42,
    n_jobs=2
)

model.fit(X_train, y_train)

rf_predictions = model.predict(X_test)

# Evaluate both models

results = []
database_rows = []

for name, predictions in [
    ("Moving Average", ma_predictions),
    ("Random Forest", rf_predictions)
]:

    mae = mean_absolute_error(y_test, predictions)

    rmse = np.sqrt(
        mean_squared_error(y_test, predictions)
    )

    r2 = r2_score(y_test, predictions)

    results.append({
        "model": name,
        "mae": mae,
        "rmse": rmse,
        "r_squared": r2
    })

    print(f"\n{name}")
    print(f"MAE: {mae:.4f}")
    print(f"RMSE: {rmse:.4f}")
    print(f"R2: {r2:.4f}")

    for row, prediction in zip(
        test.itertuples(index=False),
        predictions
    ):
        database_rows.append((
            int(row.district_id),
            name,
            "WIND_GUSTS_10M",
            row.observation_time.to_pydatetime(),
            round(float(prediction), 4),
            round(float(row.wind_gusts), 4),
            "km/h",
            round(float(mae), 4),
            round(float(rmse), 4)
        ))

# Save model evaluation

evaluation = pd.DataFrame(results)

evaluation.to_csv(
    OUTPUT_DIR / "model_evaluation.csv",
    index=False
)

best_model = evaluation.sort_values("rmse").iloc[0]

print("\nBest model:", best_model["model"])

# Save trained Random Forest model

with open(MODEL_DIR / "weather_model.pkl", "wb") as file:
    pickle.dump({
        "model": model,
        "features": features
    }, file)

# Store historical evaluation predictions in Oracle

print("\nSaving predictions to Oracle...")

try:
    cursor.execute("""
        DELETE FROM weather_predictions
        WHERE target_variable = 'WIND_GUSTS_10M'
          AND model_name IN (
              'Moving Average', 'Random Forest'
          )
          AND actual_value IS NOT NULL
          AND prediction_time >= DATE '2025-01-01'
          AND prediction_time < DATE '2026-01-01'
    """)

    cursor.executemany("""
        INSERT INTO weather_predictions (
            district_id,
            model_name,
            target_variable,
            prediction_time,
            predicted_value,
            actual_value,
            unit,
            mae,
            rmse
        )
        VALUES (
            :1, :2, :3, :4, :5,
            :6, :7, :8, :9
        )
    """, database_rows)

    connection.commit()

except Exception:
    connection.rollback()
    raise

finally:
    cursor.close()
    connection.close()

# Generate model comparison chart

evaluation.set_index("model")[
    ["mae", "rmse"]
].plot(kind="bar")

plt.title("Weather Prediction Model Comparison")
plt.ylabel("Prediction Error (km/h)")
plt.xticks(rotation=0)
plt.tight_layout()

plt.savefig(
    OUTPUT_DIR / "model_comparison.png",
    dpi=200
)

plt.close()

# Generate actual versus predicted chart

sample = test["district_id"] == test["district_id"].iloc[0]

comparison = pd.DataFrame({
    "Actual": y_test.to_numpy()[sample.to_numpy()],
    "Moving Average": ma_predictions[sample.to_numpy()],
    "Random Forest": rf_predictions[sample.to_numpy()]
}).head(168)

comparison.plot(figsize=(12, 5))

plt.title("Actual vs Predicted Wind Gusts")
plt.xlabel("Hourly observations")
plt.ylabel("Wind gusts (km/h)")
plt.tight_layout()

plt.savefig(
    OUTPUT_DIR / "prediction_comparison.png",
    dpi=200
)

plt.close()

print("\n" + "=" * 45)
print("PREDICTIVE ANALYTICS COMPLETED")
print("Predictions saved:", len(database_rows))
print("Best model:", best_model["model"])
print("Charts and model saved successfully")
print("=" * 45)