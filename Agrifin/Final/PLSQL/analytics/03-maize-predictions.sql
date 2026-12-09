CREATE TABLE maize_price_predictions (
    prediction_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    forecast_month       DATE NOT NULL,
    commodity_id         NUMBER NOT NULL REFERENCES commodities(commodity_id),
    model_name           VARCHAR2(40) NOT NULL,
    predicted_price_rwf  NUMBER(12,2) NOT NULL,
    training_end_month   DATE NOT NULL,
    holdout_mae_rwf      NUMBER(12,2) NOT NULL,
    holdout_rmse_rwf     NUMBER(12,2) NOT NULL,
    holdout_mape_pct     NUMBER(8,4) NOT NULL,
    holdout_observations NUMBER(5) NOT NULL,
    generated_at         TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT uq_maize_prediction_run
        UNIQUE (forecast_month, commodity_id, model_name, training_end_month),
    CONSTRAINT chk_maize_prediction_price CHECK (predicted_price_rwf > 0),
    CONSTRAINT chk_maize_prediction_metrics CHECK (
        holdout_mae_rwf >= 0
        AND holdout_rmse_rwf >= 0
        AND holdout_mape_pct >= 0
        AND holdout_observations > 0
    )
);
