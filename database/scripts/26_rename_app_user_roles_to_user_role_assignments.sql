/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align user-role table name with the approved ERD
*/

ALTER TABLE app_user_roles
RENAME TO user_role_assignments;