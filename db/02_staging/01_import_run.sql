-- IMPORT_RUN: one row per import of one source file, with its counts (the load report).
CREATE TABLE import_run (
  run_id          NUMBER GENERATED ALWAYS AS IDENTITY
                  CONSTRAINT pk_import_run PRIMARY KEY,
  source_file     VARCHAR2(100) NOT NULL,
  started_by      VARCHAR2(30)  NOT NULL,
  started_at      TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at     TIMESTAMP,
  rows_read       NUMBER        DEFAULT 0 NOT NULL,
  rows_loaded     NUMBER        DEFAULT 0 NOT NULL,
  rows_corrected  NUMBER        DEFAULT 0 NOT NULL,
  rows_rejected   NUMBER        DEFAULT 0 NOT NULL,
  status          VARCHAR2(8)   DEFAULT 'RUNNING' NOT NULL
                  CONSTRAINT chk_import_run_status CHECK (status IN ('RUNNING','DONE','FAILED'))
);
COMMENT ON TABLE import_run IS 'Import runs and their loaded / corrected / rejected counts';
