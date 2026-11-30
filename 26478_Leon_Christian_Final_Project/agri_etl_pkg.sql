-- ============================================================================
-- PHASE 2: AgriFin ETL Package (Corrected for Actual WFP Rwanda CSV Structure)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

-- STEP 1: Create Directory Object (Pointing to YOUR actual Data_Set folder)
CREATE OR REPLACE DIRECTORY agrifin_data_dir AS 
    'C:\Users\wasto\Documents\GitHub\PLSQL_2026_2027_1_E\26478_Leon_Christian_Final_Project\Data_Set';
GRANT READ ON DIRECTORY agrifin_data_dir TO lecturer;

-- STEP 2: External Table Matching EXACT Column Order from Screenshot
CREATE TABLE ext_wfp_prices (
    col_a           VARCHAR2(50),   -- Likely date or admin code (Column A-C hidden in screenshot)
    col_b           VARCHAR2(50),
    col_c           VARCHAR2(50),
    market_id       NUMBER,         -- Column D
    latitude        NUMBER,         -- Column E  
    longitude       NUMBER,         -- Column F
    category        VARCHAR2(100),  -- Column G
    commodity       VARCHAR2(100),  -- Column H
    commodity_id    NUMBER,         -- Column I
    unit            VARCHAR2(20),   -- Column J
    priceflag       VARCHAR2(20),   -- Column K
    pricetype       VARCHAR2(50),   -- Column L
    currency        VARCHAR2(10),   -- Column M
    col_n           VARCHAR2(50),   -- Column N (empty in screenshot)
    price           NUMBER,         -- Column O (CRITICAL: Price is HERE)
    usdprice        NUMBER          -- Column P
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
            col_a, col_b, col_c, market_id, latitude, longitude, 
            category, commodity, commodity_id, unit, priceflag, 
            pricetype, currency, col_n, price, usdprice
        )
    )
    LOCATION ('wfp_food_prices_rwa.csv')
)
REJECT LIMIT UNLIMITED;

-- STEP 3: Staging Table with Audit Columns
CREATE TABLE stg_wfp_prices (
    id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    market_id       NUMBER,
    commodity       VARCHAR2(100),
    price_date      DATE,           -- Will be derived from col_a or external source
    price_rwf       NUMBER,
    unit            VARCHAR2(20),
    load_status     VARCHAR2(20) DEFAULT 'PENDING',
    reject_reason   VARCHAR2(500),
    loaded_at       TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- STEP 4: ETL Package with BULK COLLECT + FORALL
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
            col_a       ext_wfp_prices.col_a%TYPE  -- Potential date source
        );
        
        TYPE t_ext_tab IS TABLE OF t_ext_rec INDEX BY PLS_INTEGER;
        v_ext_data t_ext_tab;
        v_cursor   SYS_REFCURSOR;
        v_loaded   PLS_INTEGER := 0;
        v_rejected PLS_INTEGER := 0;
    BEGIN
        OPEN v_cursor FOR 
            SELECT market_id, commodity, price, unit, col_a
            FROM ext_wfp_prices
            WHERE price IS NOT NULL AND price > 0;  -- Pre-filter obvious bad data
        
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
                        WHEN REGEXP_LIKE(v_ext_data(i).col_a, '^\d{4}-\d{2}-\d{2}$') 
                        THEN TO_DATE(v_ext_data(i).col_a, 'YYYY-MM-DD')
                        ELSE SYSDATE  -- Fallback if date parsing fails
                    END,
                    v_ext_data(i).price,
                    v_ext_data(i).unit,
                    CASE 
                        WHEN v_ext_data(i).price < 10 OR v_ext_data(i).price > 50000 
                        THEN 'REJECTED'
                        ELSE 'VALIDATED'
                    END,
                    CASE 
                        WHEN v_ext_data(i).price < 10 THEN 'Price too low (<10 RWF)'
                        WHEN v_ext_data(i).price > 50000 THEN 'Price outlier (>50k RWF)'
                        WHEN v_ext_data(i).commodity IS NULL THEN 'Missing commodity'
                        ELSE NULL
                    END
                );
            
            v_loaded := v_loaded + v_ext_data.COUNT;
            COMMIT;
        END LOOP;
        
        CLOSE v_cursor;
        DBMS_OUTPUT.PUT_LINE('ETL Complete: ' || v_loaded || ' rows processed');
        
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('ETL Failed: ' || SQLERRM);
            ROLLBACK;
            RAISE;
    END load_and_validate_prices;
    
    FUNCTION get_rejection_summary RETURN SYS_REFCURSOR IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR 
            SELECT load_status, 
                   COUNT(*) as cnt, 
                   LISTAGG(DISTINCT reject_reason, '; ') WITHIN GROUP (ORDER BY reject_reason) as reasons
            FROM stg_wfp_prices
            GROUP BY load_status;
        RETURN v_rc;
    END get_rejection_summary;
    
END agrifin_etl_pkg;
/