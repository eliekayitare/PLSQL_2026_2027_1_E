CREATE TABLE wfp_raw_markets (
    source_file_name VARCHAR2(255) NOT NULL,
    source_file_hash CHAR(64) NOT NULL,
    source_row_id    NUMBER NOT NULL,
    raw_market_id    VARCHAR2(50),
    raw_market       VARCHAR2(1000),
    raw_countryiso3  VARCHAR2(30),
    raw_admin1       VARCHAR2(1000),
    raw_admin2       VARCHAR2(1000),
    raw_latitude     VARCHAR2(50),
    raw_longitude    VARCHAR2(50),
    loaded_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_wfp_raw_markets
        PRIMARY KEY (source_file_name, source_file_hash, source_row_id)
);
