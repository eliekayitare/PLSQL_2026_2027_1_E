from pathlib import Path
import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
from sklearn.linear_model import LinearRegression
from sklearn.metrics import mean_squared_error

DATA_FILE = Path(__file__).resolve().parent.parent / "Data_set" / "raw_land_data.csv"
OUTPUT_DIR = Path(__file__).resolve().parent / "outputs"


def load_and_clean():
    df = pd.read_csv(DATA_FILE)
    df["district"] = df["district"].astype("string").str.strip().str.title()
    df["transaction_date"] = pd.to_datetime(df["transaction_date"], errors="coerce")
    df["year"] = df["transaction_date"].dt.year
    df["occupation_years"] = pd.to_numeric(df["occupation_years"], errors="coerce")
    df["current_status"] = df["current_status"].replace({
        "UNREGISTERD": "UNREGISTERED",
        "REGISTRD": "REGISTERED",
        "Unregistered?": "UNREGISTERED",
    })
    return df


def make_charts(df):
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    gap_status = {"UNREGISTERED", "PARTIALLY_REGISTERED", "PENDING_REG"}
    gap = df.assign(
        gap=df["current_status"].isin(gap_status)
    ).groupby("district", as_index=False)["gap"].mean()
    gap["gap_percent"] = gap["gap"] * 100
    gap.sort_values("gap_percent", ascending=False).head(20).to_csv(
        OUTPUT_DIR / "district_gap.csv", index=False
    )

    sns.set_theme(style="whitegrid")
    plt.figure(figsize=(12, 7))
    chart = sns.barplot(
        data=gap.sort_values("gap_percent", ascending=False).head(20),
        x="gap_percent", y="district"
    )
    chart.set(title="District Registration Gap", xlabel="Gap percent", ylabel="District")
    plt.tight_layout()
    plt.savefig(OUTPUT_DIR / "district_registration_gap.png", dpi=150)
    plt.close()

    application = (
        df.fillna({"application_status": "BLANK"})
        .groupby(["district", "application_status"])
        .size()
        .reset_index(name="count")
    )
    application.to_csv(OUTPUT_DIR / "application_status_by_district.csv", index=False)

    return gap


def compare_prediction(df):
    annual = (
        df.dropna(subset=["year"])
        .assign(gap=df["current_status"].isin({"UNREGISTERED", "PARTIALLY_REGISTERED", "PENDING_REG"}))
        .groupby(["district", "year"], as_index=False)["gap"].mean()
    )
    predictions = []
    for district, district_data in annual.groupby("district"):
        district_data = district_data.sort_values("year")
        if len(district_data) < 2:
            continue
        train = district_data.iloc[:-1]
        test = district_data.iloc[-1:]
        baseline_pred = float(train.iloc[-1]["gap"])
        model = LinearRegression()
        model.fit(train[["year"]], train["gap"])
        linear_pred = float(model.predict(test[["year"]])[0])
        predictions.append({
            "district": district,
            "prediction_year": int(test["year"].iloc[0]),
            "baseline_share": round(baseline_pred, 6),
            "linear_share": round(max(0.0, min(1.0, linear_pred)), 6),
            "baseline_rmse": mean_squared_error(test["gap"], [baseline_pred]),
            "model_rmse": mean_squared_error(test["gap"], [linear_pred]),
        })
    return pd.DataFrame(predictions)


def main():
    df = load_and_clean()
    gap = make_charts(df)
    predictions = compare_prediction(df)
    predictions.to_csv(OUTPUT_DIR / "district_predictions.csv", index=False)

    print("District gap rows:", len(gap))
    print("Prediction rows:", len(predictions))
    if not predictions.empty:
        print(predictions.head().to_string(index=False))


if __name__ == "__main__":
    main()
