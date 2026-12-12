-- 03_staging.sql  (run in the wildlife connection)

-- 1. Staging table: same 72 text columns as the external table, but stored inside Oracle
CREATE TABLE stg_strikes AS
SELECT * FROM ext_strikes WHERE 1 = 0;

-- 2. One row per load run (the load report comes from here)
CREATE TABLE load_runs (
    run_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_runs PRIMARY KEY,
    started_at     TIMESTAMP DEFAULT SYSTIMESTAMP,
    finished_at    TIMESTAMP,
    rows_read      NUMBER(8) DEFAULT 0,
    rows_loaded    NUMBER(8) DEFAULT 0,
    rows_rejected  NUMBER(8) DEFAULT 0,
    run_by         VARCHAR2(30) DEFAULT USER,
    status         VARCHAR2(10) DEFAULT 'RUNNING'
                   CONSTRAINT ck_runs_status CHECK (status IN ('RUNNING','DONE','FAILED'))
);

-- 3. Every rejected row, with the reason and the raw values
CREATE TABLE load_rejects (
    reject_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_rejects PRIMARY KEY,
    run_id         NUMBER       CONSTRAINT nn_rej_run NOT NULL
                                CONSTRAINT fk_rej_run REFERENCES load_runs(run_id),
    index_nr       VARCHAR2(100),
    reason_code    VARCHAR2(30) CONSTRAINT nn_rej_reason NOT NULL
                   CONSTRAINT ck_rej_reason CHECK (reason_code IN
                   ('UNKNOWN_AIRPORT','DUPLICATE_ID','BAD_DATE','FUTURE_DATE',
                    'BAD_HEIGHT','BAD_SPEED','MISSING_SPECIES','MISSING_AIRCRAFT')),
    reason_text    VARCHAR2(200),
    raw_date       VARCHAR2(100),
    raw_airport    VARCHAR2(100),
    raw_species    VARCHAR2(100),
    raw_height     VARCHAR2(100),
    raw_speed      VARCHAR2(100),
    rejected_at    TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 4. Test: copy the CSV into staging once (the PL/SQL loader will do this itself later)
INSERT INTO stg_strikes SELECT * FROM ext_strikes;
COMMIT;
SELECT COUNT(*) FROM stg_strikes;   -- should be 362423
