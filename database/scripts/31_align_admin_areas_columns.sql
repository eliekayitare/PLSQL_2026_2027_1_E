/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align ADMIN_AREAS with the approved ERD
*/

ALTER TABLE admin_areas
ADD (
    admin1_name VARCHAR2(150),
    admin2_name VARCHAR2(150)
);