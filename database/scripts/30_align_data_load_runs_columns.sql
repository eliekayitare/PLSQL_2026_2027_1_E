/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Align DATA_LOAD_RUNS columns with the approved ERD
*/

ALTER TABLE data_load_runs
RENAME COLUMN source_id TO data_source_id;

ALTER TABLE data_load_runs
RENAME COLUMN source_file_name TO source_file;

ALTER TABLE data_load_runs
RENAME COLUMN load_started_at TO started_at;

ALTER TABLE data_load_runs
RENAME COLUMN load_status TO status;

ALTER TABLE data_load_runs
ADD (
    started_by NUMBER,
    source_year NUMBER(4)
);

ALTER TABLE data_load_runs
MODIFY (
    started_by NOT NULL,
    source_year NOT NULL
);

ALTER TABLE data_load_runs
ADD CONSTRAINT fk_data_load_runs_started_by
FOREIGN KEY (started_by)
REFERENCES app_users(user_id);