/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align PRICE_PREDICTIONS columns with the approved ERD
*/

ALTER TABLE price_predictions
RENAME COLUMN target_date TO forecast_date;

ALTER TABLE price_predictions
RENAME COLUMN created_at TO generated_at;