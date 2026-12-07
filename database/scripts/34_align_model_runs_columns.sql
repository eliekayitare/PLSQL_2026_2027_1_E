/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align MODEL_RUNS columns with the approved ERD
*/

ALTER TABLE model_runs
RENAME COLUMN algorithm TO algorithm_name;

ALTER TABLE model_runs
RENAME COLUMN run_status TO status;

ALTER TABLE model_runs
RENAME COLUMN created_at TO executed_at;

ALTER TABLE model_runs
ADD executed_by NUMBER NOT NULL;

ALTER TABLE model_runs
ADD CONSTRAINT fk_model_runs_executed_by
FOREIGN KEY (executed_by)
REFERENCES app_users(user_id);