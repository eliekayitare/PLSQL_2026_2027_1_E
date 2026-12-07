/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align role-permissions table name with the approved ERD
*/

ALTER TABLE app_role_permissions
RENAME TO role_permissions;