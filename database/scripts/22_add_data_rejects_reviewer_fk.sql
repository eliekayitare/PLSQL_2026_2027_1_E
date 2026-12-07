/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Link rejected-record reviews to application users
*/

ALTER TABLE data_rejects
ADD CONSTRAINT fk_data_rejects_reviewed_by
FOREIGN KEY (reviewed_by)
REFERENCES app_users(user_id);