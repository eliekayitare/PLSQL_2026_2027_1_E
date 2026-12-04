-- ============================================================================
-- PHASE 2: Simple ETL Pipeline (External → Staging → Clean)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

-- STEP 1: Create Directory Object (Run as SYSTEM first if needed)
-- CREATE OR REPLACE DIRECTORY agrifin_data_dir AS 'C:\OracleData\AgriFin';
-- GRANT READ ON DIRECTORY agrifin_data_dir TO lecturer;

-- STEP 2: External Table for WFP CSV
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
        (price_date_raw, admin1, admin2, market, market_id,
         latitude, longitude, category, commodity, commodity_id,
         unit, priceflag, pricetype, currency, price, usdprice)
    )
    LOCATION ('wfp_food_prices_rwa.csv')
)
REJECT LIMIT UNLIMITED;

-- STEP 3: Staging Table (Holds ALL rows with validation status)
CREATE TABLE stg_wfp_prices (
    id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    market_name     VARCHAR2(100),
    commodity       VARCHAR2(100),
    price_date      DATE,
    price_rwf       NUMBER,
    unit            VARCHAR2(20),
    load_status     VARCHAR2(20) DEFAULT 'PENDING',
    reject_reason   VARCHAR2(500),
    loaded_at       TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- STEP 4: Clean Warehouse Table (Only VALIDATED rows)
CREATE TABLE clean_wfp_prices (
    id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    market_name     VARCHAR2(100) NOT NULL,
    commodity       VARCHAR2(100) NOT NULL,
    price_date      DATE NOT NULL,
    price_rwf       NUMBER NOT NULL,
    unit            VARCHAR2(20),
    cleaned_at      TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- STEP 5: Load & Validate Data
DECLARE
    v_loaded  PLS_INTEGER := 0;
    v_rejected PLS_INTEGER := 0;
BEGIN
    -- Insert ALL external rows into staging with validation logic
    INSERT INTO stg_wfp_prices (market_name, commodity, price_date, price_rwf, unit, load_status, reject_reason)
    SELECT 
        TRIM(market),
        UPPER(TRIM(commodity)),
        CASE WHEN REGEXP_LIKE(price_date_raw, '^\d{4}-\d{2}-\d{2}$') 
             THEN TO_DATE(price_date_raw, 'YYYY-MM-DD') 
             ELSE NULL END,
        price,
        TRIM(unit),
        CASE 
            WHEN price IS NULL OR price <= 0 THEN 'REJECTED'
            WHEN TRIM(commodity) IS NULL THEN 'REJECTED'
            WHEN NOT REGEXP_LIKE(price_date_raw, '^\d{4}-\d{2}-\d{2}$') THEN 'REJECTED'
            WHEN price < 10 OR price > 50000 THEN 'REJECTED'
            ELSE 'VALIDATED'
        END,
        CASE 
            WHEN price IS NULL THEN 'Missing price'
            WHEN price <= 0 THEN 'Price not positive'
            WHEN TRIM(commodity) IS NULL THEN 'Missing commodity'
            WHEN NOT REGEXP_LIKE(price_date_raw, '^\d{4}-\d{2}-\d{2}$') THEN 'Invalid date format'
            WHEN price < 10 THEN 'Price too low (<10 RWF)'
            WHEN price > 50000 THEN 'Price outlier (>50k RWF)'
            ELSE NULL
        END
    FROM ext_wfp_prices;
    
    v_loaded := SQL%ROWCOUNT;
    
    -- Move ONLY validated rows to clean warehouse
    INSERT INTO clean_wfp_prices (market_name, commodity, price_date, price_rwf, unit)
    SELECT market_name, commodity, price_date, price_rwf, unit
    FROM stg_wfp_prices
    WHERE load_status = 'VALIDATED';
    
    v_rejected := v_loaded - SQL%ROWCOUNT;
    
    COMMIT;
    
    DBMS_OUTPUT.PUT_LINE('ETL Complete: ' || v_loaded || ' total, ' || 
                         (v_loaded - v_rejected) || ' validated, ' || v_rejected || ' rejected');
END;
/