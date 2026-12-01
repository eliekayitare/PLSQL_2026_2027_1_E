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

-- STEP 3: Persistent raw landing table; this preserves every external row.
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

-- STEP 4: Staging table keeps both accepted and rejected rows for audit.
CREATE TABLE stg_wfp_prices (
    id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    market_id       NUMBER,
    commodity       VARCHAR2(100),
    price_date      DATE,           -- Parsed from price_date_raw
    price_rwf       NUMBER,
    unit            VARCHAR2(20),
    load_status     VARCHAR2(20) DEFAULT 'PENDING',
    reject_reason   VARCHAR2(500),
    loaded_at       TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- STEP 5: Curated warehouse table contains only validated prices.
CREATE TABLE clean_wfp_prices (
    id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    market_id       NUMBER NOT NULL,
    commodity       VARCHAR2(100) NOT NULL,
    price_date      DATE NOT NULL,
    price_rwf       NUMBER NOT NULL,
    unit            VARCHAR2(20),
    cleaned_at      TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- STEP 6: ETL Package with BULK COLLECT + FORALL
CREATE OR REPLACE PACKAGE agrifin_etl_pkg IS
    PROCEDURE load_and_validate_prices;
    FUNCTION get_rejection_summary RETURN SYS_REFCURSOR;
END agrifin_etl_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_etl_pkg IS
    PROCEDURE load_and_validate_prices IS
        v_batch_size CONSTANT PLS_INTEGER := 10000;
        TYPE t_ext_rec IS RECORD (
            market_id   ext_wfp_prices.market_id%TYPE,
            commodity   ext_wfp_prices.commodity%TYPE,
            price       ext_wfp_prices.price%TYPE,
            unit        ext_wfp_prices.unit%TYPE,
            price_date_raw ext_wfp_prices.price_date_raw%TYPE
        );
        TYPE t_ext_tab IS TABLE OF t_ext_rec INDEX BY PLS_INTEGER;
        v_ext_data t_ext_tab;
        v_cursor   SYS_REFCURSOR;
        v_raw_loaded PLS_INTEGER := 0;
        v_staged     PLS_INTEGER := 0;
        v_cleaned    PLS_INTEGER := 0;
    BEGIN
        DELETE FROM clean_wfp_prices;
        DELETE FROM stg_wfp_prices;
        DELETE FROM raw_wfp_prices;

        INSERT INTO raw_wfp_prices (
            price_date_raw, admin1, admin2, market, market_id,
            latitude, longitude, category, commodity, commodity_id,
            unit, priceflag, pricetype, currency, price, usdprice
        )
        SELECT price_date_raw, admin1, admin2, market, market_id,
               latitude, longitude, category, commodity, commodity_id,
               unit, priceflag, pricetype, currency, price, usdprice
        FROM ext_wfp_prices;
        v_raw_loaded := SQL%ROWCOUNT;

        OPEN v_cursor FOR
            SELECT market_id, commodity, price, unit, price_date_raw
            FROM raw_wfp_prices;

        LOOP
            FETCH v_cursor BULK COLLECT INTO v_ext_data LIMIT v_batch_size;
            EXIT WHEN v_ext_data.COUNT = 0;

            FORALL i IN 1..v_ext_data.COUNT SAVE EXCEPTIONS
                INSERT INTO stg_wfp_prices (
                    market_id, commodity, price_date, price_rwf, unit, load_status, reject_reason
                ) VALUES (
                    v_ext_data(i).market_id,
                    UPPER(TRIM(v_ext_data(i).commodity)),
                    CASE
                        WHEN REGEXP_LIKE(v_ext_data(i).price_date_raw, '^\d{4}-\d{2}-\d{2}$')
                        THEN TO_DATE(v_ext_data(i).price_date_raw, 'YYYY-MM-DD')
                        ELSE NULL
                    END,
                    v_ext_data(i).price,
                    v_ext_data(i).unit,
                    CASE
                        WHEN v_ext_data(i).price IS NULL
                          OR v_ext_data(i).price <= 0
                          OR TRIM(v_ext_data(i).commodity) IS NULL
                          OR NOT REGEXP_LIKE(v_ext_data(i).price_date_raw, '^\d{4}-\d{2}-\d{2}$')
                          OR v_ext_data(i).price < 10
                          OR v_ext_data(i).price > 50000
                        THEN 'REJECTED'
                        ELSE 'VALIDATED'
                    END,
                    CASE
                        WHEN v_ext_data(i).price IS NULL THEN 'Missing price'
                        WHEN v_ext_data(i).price <= 0 THEN 'Price is not positive'
                        WHEN TRIM(v_ext_data(i).commodity) IS NULL THEN 'Missing commodity'
                        WHEN NOT REGEXP_LIKE(v_ext_data(i).price_date_raw, '^\d{4}-\d{2}-\d{2}$')
                        THEN 'Missing or invalid price date'
                        WHEN v_ext_data(i).price < 10 THEN 'Price too low (<10 RWF)'
                        WHEN v_ext_data(i).price > 50000 THEN 'Price outlier (>50k RWF)'
                        ELSE NULL
                    END
                );

            v_staged := v_staged + v_ext_data.COUNT;
        END LOOP;

        CLOSE v_cursor;

        INSERT INTO clean_wfp_prices (
            market_id, commodity, price_date, price_rwf, unit
        )
        SELECT market_id, commodity, price_date, price_rwf, unit
        FROM stg_wfp_prices
        WHERE load_status = 'VALIDATED';
        v_cleaned := SQL%ROWCOUNT;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE(
            'ETL Complete: ' || v_raw_loaded || ' raw, ' ||
            v_staged || ' staged, ' || v_cleaned || ' clean rows'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('ETL Failed: ' || SQLERRM);
            IF v_cursor%ISOPEN THEN
                CLOSE v_cursor;
            END IF;
            ROLLBACK;
            RAISE;
    END load_and_validate_prices;

    FUNCTION get_rejection_summary RETURN SYS_REFCURSOR IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT load_status,
                   COUNT(*) AS cnt,
                   LISTAGG(DISTINCT reject_reason, '; ') WITHIN GROUP (ORDER BY reject_reason) as reasons
            FROM stg_wfp_prices
            GROUP BY load_status;
        RETURN v_rc;
    END get_rejection_summary;
END agrifin_etl_pkg;
/