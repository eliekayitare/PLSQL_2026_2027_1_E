/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align AUDIT_LOG columns with the approved ERD
*/

ALTER TABLE audit_log
RENAME COLUMN table_name TO object_name;

ALTER TABLE audit_log
RENAME COLUMN changed_at TO action_at;

