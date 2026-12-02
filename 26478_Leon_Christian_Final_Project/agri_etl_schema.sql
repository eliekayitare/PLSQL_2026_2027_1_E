CREATE TABLE raw_wfp_prices (
    raw_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    price_date_raw  VARCHAR2(10),
    admin1          VARCHAR2(100),
    admin2          VARCHAR2(100),
    market          VARCHAR2(100),
    market_id       NUMBER,
    latitude        NUMBER,
    longitude       NUMBER,
    category        VARCHAR2(100),
    commodity       VARCHAR2(100),
    commodity_id    NUMBER,
    unit            VARCHAR2(20),
    priceflag       VARCHAR2(20),
    pricetype       VARCHAR2(50),
    currency        VARCHAR2(10),
    price           NUMBER,
    usdprice        NUMBER,
    raw_loaded_at   TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE TABLE stg_wfp_prices (
    id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_raw_id   NUMBER NOT NULL,
    etl_run_id      NUMBER NOT NULL,
    market_id       NUMBER,
    commodity       VARCHAR2(100),
    price_date      DATE,
    price_rwf       NUMBER,
    unit            VARCHAR2(20),
    load_status     VARCHAR2(20) DEFAULT 'PENDING',
    reject_reason   VARCHAR2(500),
    loaded_at       TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT uq_stg_wfp_run_source UNIQUE (etl_run_id, source_raw_id)
);

CREATE TABLE clean_wfp_prices (
    id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    market_id       NUMBER NOT NULL,
    commodity       VARCHAR2(100) NOT NULL,
    price_date      DATE NOT NULL,
    price_rwf       NUMBER NOT NULL,
    unit            VARCHAR2(20),
    cleaned_at      TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE agrifin_etl_run_seq START WITH 1 INCREMENT BY 1 NOCACHE;

CREATE TABLE etl_wfp_price_rejections (
    rejection_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    etl_run_id      NUMBER NOT NULL,
    source_raw_id   NUMBER NOT NULL,
    price_date_raw  VARCHAR2(10),
    admin1          VARCHAR2(100),
    admin2          VARCHAR2(100),
    market          VARCHAR2(100),
    market_id       NUMBER,
    latitude        NUMBER,
    longitude       NUMBER,
    category        VARCHAR2(100),
    commodity       VARCHAR2(100),
    commodity_id    NUMBER,
    unit            VARCHAR2(20),
    priceflag       VARCHAR2(20),
    pricetype       VARCHAR2(50),
    currency        VARCHAR2(10),
    price           NUMBER,
    usdprice        NUMBER,
    reject_reason   VARCHAR2(500) NOT NULL,
    rejected_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT uq_etl_wfp_rejection UNIQUE (etl_run_id, source_raw_id)
);

CREATE INDEX idx_etl_wfp_rej_run ON etl_wfp_price_rejections (etl_run_id);
