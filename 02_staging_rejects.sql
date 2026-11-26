-- =====================================================================
-- AIRSURE RWANDA - SEQUENCES, STAGING, BATCHES & REJECTS
-- =====================================================================

CREATE SEQUENCE seq_load_batches START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_data_rejects START WITH 1 INCREMENT BY 1;

CREATE TABLE staging_air_raw (
    raw_line_no      NUMBER,
    region_code      VARCHAR2(50),
    zone_name        VARCHAR2(150),
    zone_type        VARCHAR2(50),
    station_code     VARCHAR2(50),
    station_name     VARCHAR2(150),
    pollutant_code   VARCHAR2(50),
    unit_symbol      VARCHAR2(50),
    measured_at_str  VARCHAR2(60),
    measured_val_str VARCHAR2(60),
    air_quality_str  VARCHAR2(60)
);

CREATE TABLE load_batches (
    batch_id      NUMBER        NOT NULL,
    loaded_by     VARCHAR2(80)  NOT NULL,
    source_name   VARCHAR2(150) NOT NULL,
    rows_read     NUMBER        DEFAULT 0 NOT NULL,
    rows_loaded   NUMBER        DEFAULT 0 NOT NULL,
    rows_rejected NUMBER        DEFAULT 0 NOT NULL,
    started_at    DATE          DEFAULT SYSDATE NOT NULL,
    finished_at   DATE,
    CONSTRAINT pk_load_batches PRIMARY KEY (batch_id)
);

CREATE TABLE data_rejects (
    reject_id     NUMBER        NOT NULL,
    batch_id      NUMBER        NOT NULL,
    raw_line_no   NUMBER,
    reject_reason VARCHAR2(80)  NOT NULL,
    reject_detail VARCHAR2(400) NOT NULL,
    raw_payload   VARCHAR2(1000),
    rejected_at   DATE          DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_data_rejects PRIMARY KEY (reject_id),
    CONSTRAINT fk_rejects_batch FOREIGN KEY (batch_id) REFERENCES load_batches (batch_id)
);