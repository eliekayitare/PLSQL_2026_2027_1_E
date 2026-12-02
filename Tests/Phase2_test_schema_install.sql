-- Connect as AGRIFIN_ETL_TEST. Copy the fixture CSV into the server-side
-- AGRIFIN_DATA_DIR before running this script.
WHENEVER SQLERROR EXIT SQL.SQLCODE

DECLARE
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'AGRIFIN_ETL_TEST' THEN
        RAISE_APPLICATION_ERROR(-20008, 'Install only as AGRIFIN_ETL_TEST.');
    END IF;
END;
/

CREATE TABLE ext_wfp_prices_fixture (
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
    usdprice        NUMBER
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY agrifin_data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        FIELDS TERMINATED BY ','
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (
            price_date_raw, admin1, admin2, market, market_id,
            latitude, longitude, category, commodity, commodity_id,
            unit, priceflag, pricetype, currency, price, usdprice
        )
    )
    LOCATION ('wfp_price_duplicate_fixture.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE ext_wfp_prices_source (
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
    usdprice        NUMBER
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY agrifin_data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        FIELDS TERMINATED BY ','
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (
            price_date_raw, admin1, admin2, market, market_id,
            latitude, longitude, category, commodity, commodity_id,
            unit, priceflag, pricetype, currency, price, usdprice
        )
    )
    LOCATION ('wfp_food_prices_rwa.csv')
)
REJECT LIMIT UNLIMITED;

CREATE SYNONYM ext_wfp_prices FOR ext_wfp_prices_fixture;

@@..\26478_Leon_Christian_Final_Project\agri_etl_schema.sql
@@..\26478_Leon_Christian_Final_Project\agri_etl_pkg_code.sql
