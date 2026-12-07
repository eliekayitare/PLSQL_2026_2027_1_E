-- REJECTED_RECORD: every bad value found by the import, with the reason. Bad rows are never lost.
CREATE TABLE rejected_record (
  rejected_id   NUMBER GENERATED ALWAYS AS IDENTITY
                CONSTRAINT pk_rejected_record PRIMARY KEY,
  run_id        NUMBER        NOT NULL CONSTRAINT fk_rejected_record_run REFERENCES import_run,
  source_file   VARCHAR2(100) NOT NULL,
  source_row    NUMBER,
  source_key    VARCHAR2(40),
  column_name   VARCHAR2(30),
  raw_value     VARCHAR2(400),
  reason_code   VARCHAR2(10)  NOT NULL,
  reason_text   VARCHAR2(300) NOT NULL,
  action        VARCHAR2(9)   NOT NULL
                CONSTRAINT chk_rejected_record_action CHECK (action IN ('REJECTED','CORRECTED')),
  logged_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_rejected_record_run ON rejected_record (run_id);
COMMENT ON TABLE rejected_record IS 'Rejected or corrected source values, with reason codes';
