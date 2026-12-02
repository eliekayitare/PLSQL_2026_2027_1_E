-- ============================================================================
-- PHASE 2: AgriFin ETL Package (Corrected for Actual WFP Rwanda CSV Structure)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

-- STEP 1: Run as SYSTEM/DBA; then run the remaining steps as LECTURER
CREATE OR REPLACE DIRECTORY agrifin_data_dir AS
    'C:\OracleData\AgriFin';
GRANT READ, WRITE ON DIRECTORY agrifin_data_dir TO lecturer;

-- STEP 2: External Table Matching the CSV header order
CREATE TABLE ext_wfp_prices (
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

-- STEP 3: ETL tables, run sequence, and persistent rejection history.
@@agri_etl_schema.sql

-- STEP 4: Bulk ETL package with duplicate detection and rejection logging.
@@agri_etl_pkg_code.sql