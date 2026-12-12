from pathlib import Path
import csv
import oracledb

from config import oracle_config

CSV_FILE = Path(__file__).resolve().parent / "outputs" / "district_predictions.csv"


def main():
    if not CSV_FILE.exists():
        raise FileNotFoundError("Run eda_and_prediction.py first")

    cfg = oracle_config()
    with oracledb.connect(**cfg) as connection:
        with connection.cursor() as cursor:
            inserted = 0
            with CSV_FILE.open("r", encoding="utf-8-sig", newline="") as handle:
                for row in csv.DictReader(handle):
                    cursor.execute(
                        """
                        MERGE INTO predictions p
                        USING (
                            SELECT d.district_id,
                                   :prediction_year prediction_year,
                                   :baseline_share baseline_share,
                                   :linear_share linear_share,
                                   :baseline_rmse baseline_rmse,
                                   :model_rmse model_rmse
                            FROM districts d
                            WHERE d.district_name = :district_name
                        ) s
                        ON (p.district_id = s.district_id
                            AND p.prediction_year = s.prediction_year)
                        WHEN MATCHED THEN UPDATE SET
                            p.baseline_share = s.baseline_share,
                            p.linear_share = s.linear_share,
                            p.baseline_rmse = s.baseline_rmse,
                            p.model_rmse = s.model_rmse
                        WHEN NOT MATCHED THEN INSERT (
                            district_id,prediction_year,baseline_share,linear_share,
                            baseline_rmse,model_rmse
                        ) VALUES (
                            s.district_id,s.prediction_year,s.baseline_share,
                            s.linear_share,s.baseline_rmse,s.model_rmse
                        )
                        """,
                        {
                            "district_name": row["district"],
                            "prediction_year": int(row["prediction_year"]),
                            "baseline_share": float(row["baseline_share"]),
                            "linear_share": float(row["linear_share"]),
                            "baseline_rmse": float(row["baseline_rmse"]),
                            "model_rmse": float(row["model_rmse"]),
                        },
                    )
                    inserted += cursor.rowcount
        connection.commit()
    print(f"Prediction rows processed: {inserted}")


if __name__ == "__main__":
    main()
