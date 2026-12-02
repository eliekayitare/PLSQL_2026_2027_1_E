CREATE OR REPLACE PACKAGE agrifin_etl_pkg IS
    PROCEDURE load_and_validate_prices;
    FUNCTION get_rejection_summary RETURN SYS_REFCURSOR;
    FUNCTION get_rejection_history RETURN SYS_REFCURSOR;
END agrifin_etl_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_etl_pkg IS
    PROCEDURE load_and_validate_prices IS
        v_batch_size CONSTANT PLS_INTEGER := 10000;
        v_run_id     NUMBER;

        TYPE t_ext_rec IS RECORD (
            raw_id             raw_wfp_prices.raw_id%TYPE,
            market_id          raw_wfp_prices.market_id%TYPE,
            commodity_id       raw_wfp_prices.commodity_id%TYPE,
            category           raw_wfp_prices.category%TYPE,
            commodity          raw_wfp_prices.commodity%TYPE,
            price              raw_wfp_prices.price%TYPE,
            unit               raw_wfp_prices.unit%TYPE,
            priceflag          raw_wfp_prices.priceflag%TYPE,
            pricetype          raw_wfp_prices.pricetype%TYPE,
            currency           raw_wfp_prices.currency%TYPE,
            price_date_raw     raw_wfp_prices.price_date_raw%TYPE,
            duplicate_count    PLS_INTEGER,
            priced_count       PLS_INTEGER,
            min_price          raw_wfp_prices.price%TYPE,
            max_price          raw_wfp_prices.price%TYPE,
            key_is_complete    PLS_INTEGER
        );
        TYPE t_ext_tab IS TABLE OF t_ext_rec INDEX BY PLS_INTEGER;

        v_ext_data   t_ext_tab;
        v_cursor     SYS_REFCURSOR;
        v_raw_loaded PLS_INTEGER := 0;
        v_staged     PLS_INTEGER := 0;
        v_cleaned    PLS_INTEGER := 0;
        v_rejected   PLS_INTEGER := 0;
    BEGIN
        SELECT agrifin_etl_run_seq.NEXTVAL
        INTO v_run_id
        FROM dual;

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
            SELECT raw_id,
                   market_id,
                   commodity_id,
                   category,
                   commodity,
                   price,
                   unit,
                   priceflag,
                   pricetype,
                   currency,
                   price_date_raw,
                   COUNT(*) OVER (
                       PARTITION BY TRIM(price_date_raw),
                                    market_id,
                                    commodity_id,
                                    UPPER(TRIM(category)),
                                    UPPER(TRIM(unit)),
                                    LOWER(TRIM(priceflag)),
                                    LOWER(TRIM(pricetype)),
                                    UPPER(TRIM(currency))
                   ) AS duplicate_count,
                   COUNT(price) OVER (
                       PARTITION BY TRIM(price_date_raw),
                                    market_id,
                                    commodity_id,
                                    UPPER(TRIM(category)),
                                    UPPER(TRIM(unit)),
                                    LOWER(TRIM(priceflag)),
                                    LOWER(TRIM(pricetype)),
                                    UPPER(TRIM(currency))
                   ) AS priced_count,
                   MIN(price) OVER (
                       PARTITION BY TRIM(price_date_raw),
                                    market_id,
                                    commodity_id,
                                    UPPER(TRIM(category)),
                                    UPPER(TRIM(unit)),
                                    LOWER(TRIM(priceflag)),
                                    LOWER(TRIM(pricetype)),
                                    UPPER(TRIM(currency))
                   ) AS min_price,
                   MAX(price) OVER (
                       PARTITION BY TRIM(price_date_raw),
                                    market_id,
                                    commodity_id,
                                    UPPER(TRIM(category)),
                                    UPPER(TRIM(unit)),
                                    LOWER(TRIM(priceflag)),
                                    LOWER(TRIM(pricetype)),
                                    UPPER(TRIM(currency))
                   ) AS max_price,
                   CASE
                       WHEN TRIM(price_date_raw) IS NOT NULL
                        AND market_id IS NOT NULL
                        AND commodity_id IS NOT NULL
                        AND TRIM(category) IS NOT NULL
                        AND TRIM(unit) IS NOT NULL
                        AND TRIM(priceflag) IS NOT NULL
                        AND TRIM(pricetype) IS NOT NULL
                        AND TRIM(currency) IS NOT NULL
                       THEN 1
                       ELSE 0
                   END AS key_is_complete
            FROM raw_wfp_prices;

        LOOP
            FETCH v_cursor BULK COLLECT INTO v_ext_data LIMIT v_batch_size;
            EXIT WHEN v_ext_data.COUNT = 0;

            FORALL i IN 1..v_ext_data.COUNT SAVE EXCEPTIONS
                INSERT INTO stg_wfp_prices (
                    source_raw_id, etl_run_id, market_id, commodity,
                    price_date, price_rwf, unit, load_status, reject_reason
                ) VALUES (
                    v_ext_data(i).raw_id,
                    v_run_id,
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
                          OR v_ext_data(i).market_id IS NULL
                          OR v_ext_data(i).commodity_id IS NULL
                          OR TRIM(v_ext_data(i).category) IS NULL
                          OR TRIM(v_ext_data(i).unit) IS NULL
                          OR TRIM(v_ext_data(i).priceflag) IS NULL
                          OR TRIM(v_ext_data(i).pricetype) IS NULL
                          OR TRIM(v_ext_data(i).currency) IS NULL
                          OR v_ext_data(i).price < 10
                          OR v_ext_data(i).price > 50000
                          OR (
                              v_ext_data(i).key_is_complete = 1
                              AND v_ext_data(i).duplicate_count > 1
                          )
                        THEN 'REJECTED'
                        ELSE 'VALIDATED'
                    END,
                    CASE
                        WHEN v_ext_data(i).price IS NULL THEN 'Missing price'
                        WHEN v_ext_data(i).price <= 0 THEN 'Price is not positive'
                        WHEN TRIM(v_ext_data(i).commodity) IS NULL THEN 'Missing commodity'
                        WHEN NOT REGEXP_LIKE(v_ext_data(i).price_date_raw, '^\d{4}-\d{2}-\d{2}$')
                        THEN 'Missing or invalid price date'
                        WHEN v_ext_data(i).market_id IS NULL THEN 'Missing market ID'
                        WHEN v_ext_data(i).commodity_id IS NULL THEN 'Missing commodity ID'
                        WHEN TRIM(v_ext_data(i).category) IS NULL THEN 'Missing category'
                        WHEN TRIM(v_ext_data(i).unit) IS NULL THEN 'Missing unit'
                        WHEN TRIM(v_ext_data(i).priceflag) IS NULL THEN 'Missing price flag'
                        WHEN TRIM(v_ext_data(i).pricetype) IS NULL THEN 'Missing price type'
                        WHEN TRIM(v_ext_data(i).currency) IS NULL THEN 'Missing currency'
                        WHEN v_ext_data(i).price < 10 THEN 'Price too low (<10 RWF)'
                        WHEN v_ext_data(i).price > 50000 THEN 'Price outlier (>50k RWF)'
                        WHEN v_ext_data(i).key_is_complete = 1
                         AND v_ext_data(i).duplicate_count > 1
                         AND v_ext_data(i).priced_count = v_ext_data(i).duplicate_count
                         AND v_ext_data(i).min_price = v_ext_data(i).max_price
                        THEN 'Duplicate WFP observation: identical key and price'
                        WHEN v_ext_data(i).key_is_complete = 1
                         AND v_ext_data(i).duplicate_count > 1
                        THEN 'Conflicting WFP observation: same key, different price'
                        ELSE NULL
                    END
                );

            v_staged := v_staged + v_ext_data.COUNT;
        END LOOP;

        CLOSE v_cursor;

        INSERT INTO etl_wfp_price_rejections (
            etl_run_id, source_raw_id, price_date_raw, admin1, admin2, market,
            market_id, latitude, longitude, category, commodity, commodity_id,
            unit, priceflag, pricetype, currency, price, usdprice, reject_reason
        )
        SELECT s.etl_run_id, r.raw_id, r.price_date_raw, r.admin1, r.admin2, r.market,
               r.market_id, r.latitude, r.longitude, r.category, r.commodity,
               r.commodity_id, r.unit, r.priceflag, r.pricetype, r.currency,
               r.price, r.usdprice, s.reject_reason
        FROM stg_wfp_prices s
        JOIN raw_wfp_prices r
          ON r.raw_id = s.source_raw_id
        WHERE s.etl_run_id = v_run_id
          AND s.load_status = 'REJECTED';
        v_rejected := SQL%ROWCOUNT;

        INSERT INTO clean_wfp_prices (
            market_id, commodity, price_date, price_rwf, unit
        )
        SELECT market_id, commodity, price_date, price_rwf, unit
        FROM stg_wfp_prices
        WHERE etl_run_id = v_run_id
          AND load_status = 'VALIDATED';
        v_cleaned := SQL%ROWCOUNT;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE(
            'ETL Run ' || v_run_id || ' complete: ' || v_raw_loaded || ' raw, ' ||
            v_staged || ' staged, ' || v_cleaned || ' clean, ' ||
            v_rejected || ' rejected rows logged'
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
                   LISTAGG(DISTINCT reject_reason, '; ') WITHIN GROUP (ORDER BY reject_reason) AS reasons
            FROM stg_wfp_prices
            GROUP BY load_status;
        RETURN v_rc;
    END get_rejection_summary;

    FUNCTION get_rejection_history RETURN SYS_REFCURSOR IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT etl_run_id,
                   reject_reason,
                   COUNT(*) AS rejected_rows,
                   MIN(rejected_at) AS first_rejected_at,
                   MAX(rejected_at) AS last_rejected_at
            FROM etl_wfp_price_rejections
            GROUP BY etl_run_id, reject_reason
            ORDER BY etl_run_id, reject_reason;
        RETURN v_rc;
    END get_rejection_history;
END agrifin_etl_pkg;
/
