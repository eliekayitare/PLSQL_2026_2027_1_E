/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align PRICE_OBSERVATIONS primary key column with the ERD
*/

ALTER TABLE price_observations
RENAME COLUMN observation_id TO price_observation_id;