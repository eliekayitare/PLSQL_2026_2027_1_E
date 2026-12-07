/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align UNITS columns with the approved ERD
*/

ALTER TABLE units
RENAME COLUMN unit_name TO unit_code;

ALTER TABLE units
ADD description VARCHAR2(255);