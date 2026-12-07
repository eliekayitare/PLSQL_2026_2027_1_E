/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align DATA_SOURCES columns with the approved ERD
*/

ALTER TABLE data_sources
RENAME COLUMN source_id TO data_source_id;

ALTER TABLE data_sources
ADD (
    provider VARCHAR2(150),
    license_name VARCHAR2(150)
);