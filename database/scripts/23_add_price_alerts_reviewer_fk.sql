/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Link price alert reviews to application users
*/

ALTER TABLE price_alerts
ADD CONSTRAINT fk_price_alerts_reviewed_by
FOREIGN KEY (reviewed_by)
REFERENCES app_users(user_id);
