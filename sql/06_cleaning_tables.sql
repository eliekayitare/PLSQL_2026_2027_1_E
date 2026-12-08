-- 06_cleaning_tables.sql
-- Tables used by the data-cleaning load: rejected rows and a per-run report.


CREATE TABLE rejected_records (
    reject_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_rejected PRIMARY KEY,
    source_table   VARCHAR2(30)   NOT NULL,
    source_key     VARCHAR2(100),
    reject_reason  VARCHAR2(200)  NOT NULL,
    raw_data       VARCHAR2(4000),
    rejected_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

-- NEW: one row per load run (rows read / loaded / rejected)
CREATE TABLE etl_run_log (
    run_id          NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_etl_run PRIMARY KEY,
    source_table    VARCHAR2(30)  NOT NULL,
    rows_read       NUMBER        NOT NULL,
    rows_loaded     NUMBER        NOT NULL,
    rows_rejected   NUMBER        NOT NULL,
    run_started     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    run_finished    TIMESTAMP
);