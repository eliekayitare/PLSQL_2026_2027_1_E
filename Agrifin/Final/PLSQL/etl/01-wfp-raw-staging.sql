CREATE TABLE wfp_raw_prices (
    source_file_name VARCHAR2(255) NOT NULL,
    source_file_hash CHAR(64) NOT NULL,
    source_row_id    NUMBER NOT NULL,
    raw_date         VARCHAR2(30),
    raw_admin1       VARCHAR2(1000),
    raw_admin2       VARCHAR2(1000),
    raw_market       VARCHAR2(1000),
    raw_market_id    VARCHAR2(50),
    raw_latitude     VARCHAR2(50),
    raw_longitude    VARCHAR2(50),
    raw_category     VARCHAR2(1000),
    raw_commodity    VARCHAR2(1000),
    raw_commodity_id VARCHAR2(50),
    raw_unit         VARCHAR2(100),
    raw_priceflag    VARCHAR2(100),
    raw_pricetype    VARCHAR2(100),
    raw_currency     VARCHAR2(30),
    raw_price        VARCHAR2(100),
    raw_usdprice     VARCHAR2(100),
    loaded_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_wfp_raw_prices
        PRIMARY KEY (source_file_name, source_file_hash, source_row_id)
);
