-- Ensure every AgriFin table has at least five records for development tests.
-- Run only in your development schema, after 00-05 have been applied.
-- Preloaded market, price, screening, staging, and forecast tables with five
-- or more records are left unchanged. Transactional test fixtures are added
-- only when their stable DEMO identifiers are not already present.
-- Synthetic records are visibly marked DEMO.
-- The script is safe to rerun and does not delete or update existing rows.
--
-- Run as a standalone script in a session with no unrelated uncommitted work.
-- In VS Code / Oracle SQL Developer, use Run Script (F5), not Run Query.
-- The block commits on success and rolls back on error.

DECLARE
    l_demo_hash CONSTANT CHAR(64) := RPAD('D', 64, 'D');
BEGIN
    INSERT INTO provinces (province_name)
    SELECT 'DEMO Province ' || TO_CHAR(n, 'FM00')
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5)
    WHERE (SELECT COUNT(*) FROM provinces) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM provinces p
          WHERE p.province_name = 'DEMO Province ' || TO_CHAR(n, 'FM00')
      );

    INSERT INTO districts (district_name, province_id)
    SELECT
        'DEMO District ' || TO_CHAR(n.n, 'FM00'),
        p.province_id
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN (
        SELECT province_id,
               ROW_NUMBER() OVER (ORDER BY province_id) AS row_num
        FROM provinces
    ) p ON p.row_num = n.n
    WHERE (SELECT COUNT(*) FROM districts) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM districts d
          WHERE d.district_name = 'DEMO District ' || TO_CHAR(n.n, 'FM00')
            AND d.province_id = p.province_id
      );

    INSERT INTO markets (
        market_id, market_name, district_id, latitude, longitude
    )
    SELECT
        990000 + n.n,
        'DEMO Market ' || TO_CHAR(n.n, 'FM00'),
        d.district_id,
        -1.90 + n.n * 0.01,
        29.90 + n.n * 0.01
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN (
        SELECT district_id,
               ROW_NUMBER() OVER (ORDER BY district_id) AS row_num
        FROM districts
    ) d ON d.row_num = n.n
    WHERE (SELECT COUNT(*) FROM markets) < 5
      AND NOT EXISTS (
          SELECT 1 FROM markets m WHERE m.market_id = 990000 + n.n
      );

    INSERT INTO commodity_categories (category_name)
    SELECT 'DEMO Category ' || TO_CHAR(n, 'FM00')
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5)
    WHERE (SELECT COUNT(*) FROM commodity_categories) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM commodity_categories cc
          WHERE cc.category_name = 'DEMO Category ' || TO_CHAR(n, 'FM00')
      );

    INSERT INTO commodities (
        commodity_id,
        commodity_name,
        category_id,
        unit,
        unit_type,
        is_non_comparable
    )
    SELECT
        990000 + n.n,
        'DEMO Maize ' || TO_CHAR(n.n, 'FM00'),
        cc.category_id,
        'KG',
        'WEIGHT',
        'N'
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN (
        SELECT category_id,
               ROW_NUMBER() OVER (ORDER BY category_id) AS row_num
        FROM commodity_categories
    ) cc ON cc.row_num = n.n
    WHERE (SELECT COUNT(*) FROM commodities) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM commodities c
          WHERE c.commodity_id = 990000 + n.n
      );

    INSERT INTO harvest_seasons (
        season_code, season_start_date, season_end_date
    )
    SELECT
        'DEMO-' || TO_CHAR(n, 'FM00'),
        ADD_MONTHS(DATE '2025-01-01', (n - 1) * 3),
        ADD_MONTHS(DATE '2025-01-01', n * 3) - 1
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5)
    WHERE NOT EXISTS (
        SELECT 1
        FROM harvest_seasons hs
        WHERE hs.season_code = 'DEMO-' || TO_CHAR(n, 'FM00')
    );

    INSERT INTO farmers (name, district_id, status)
    SELECT
        'DEMO Farmer ' || TO_CHAR(n.n, 'FM00'),
        d.district_id,
        CASE WHEN n.n = 5 THEN 'INACTIVE' ELSE 'ACTIVE' END
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN (
        SELECT district_id,
               ROW_NUMBER() OVER (ORDER BY district_id) AS row_num
        FROM districts
    ) d ON d.row_num = n.n
    WHERE NOT EXISTS (
        SELECT 1
        FROM farmers f
        WHERE f.name = 'DEMO Farmer ' || TO_CHAR(n.n, 'FM00')
    );

    INSERT INTO farmer_pseudonyms (farmer_id)
    SELECT f.farmer_id
    FROM farmers f
    WHERE f.name LIKE 'DEMO Farmer %'
      AND NOT EXISTS (
          SELECT 1
          FROM farmer_pseudonyms fp
          WHERE fp.farmer_id = f.farmer_id
      );

    INSERT INTO wfp_raw_markets (
        source_file_name,
        source_file_hash,
        source_row_id,
        raw_market_id,
        raw_market,
        raw_countryiso3,
        raw_admin1,
        raw_admin2,
        raw_latitude,
        raw_longitude
    )
    SELECT
        'AGRIFIN_DEMO_MARKETS.csv',
        l_demo_hash,
        990000 + n.n,
        TO_CHAR(990000 + n.n),
        'DEMO Market ' || TO_CHAR(n.n, 'FM00'),
        'RWA',
        'DEMO Province ' || TO_CHAR(n.n, 'FM00'),
        'DEMO District ' || TO_CHAR(n.n, 'FM00'),
        TO_CHAR(-1.90 + n.n * 0.01, 'FM990D0000',
            'NLS_NUMERIC_CHARACTERS=''.,'''),
        TO_CHAR(29.90 + n.n * 0.01, 'FM990D0000',
            'NLS_NUMERIC_CHARACTERS=''.,''')
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    WHERE (SELECT COUNT(*) FROM wfp_raw_markets) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM wfp_raw_markets rm
          WHERE rm.source_file_name = 'AGRIFIN_DEMO_MARKETS.csv'
            AND rm.source_file_hash = l_demo_hash
            AND rm.source_row_id = 990000 + n.n
      );

    INSERT INTO wfp_raw_prices (
        source_file_name,
        source_file_hash,
        source_row_id,
        raw_date,
        raw_admin1,
        raw_admin2,
        raw_market,
        raw_market_id,
        raw_latitude,
        raw_longitude,
        raw_category,
        raw_commodity,
        raw_commodity_id,
        raw_unit,
        raw_priceflag,
        raw_pricetype,
        raw_currency,
        raw_price,
        raw_usdprice
    )
    SELECT
        'AGRIFIN_DEMO_PRICES.csv',
        l_demo_hash,
        990000 + n.n,
        TO_CHAR(DATE '2025-02-01' + n.n - 1, 'YYYY-MM-DD'),
        'DEMO Province ' || TO_CHAR(n.n, 'FM00'),
        'DEMO District ' || TO_CHAR(n.n, 'FM00'),
        'DEMO Market ' || TO_CHAR(n.n, 'FM00'),
        TO_CHAR(990000 + n.n),
        TO_CHAR(-1.90 + n.n * 0.01, 'FM990D0000',
            'NLS_NUMERIC_CHARACTERS=''.,'''),
        TO_CHAR(29.90 + n.n * 0.01, 'FM990D0000',
            'NLS_NUMERIC_CHARACTERS=''.,'''),
        'DEMO Category ' || TO_CHAR(n.n, 'FM00'),
        'DEMO Maize ' || TO_CHAR(n.n, 'FM00'),
        TO_CHAR(990000 + n.n),
        'KG',
        'DEMO',
        'Retail',
        'RWF',
        TO_CHAR(100 + n.n * 10),
        TO_CHAR(n.n, 'FM990D00', 'NLS_NUMERIC_CHARACTERS=''.,''')
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    WHERE (SELECT COUNT(*) FROM wfp_raw_prices) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM wfp_raw_prices rp
          WHERE rp.source_file_name = 'AGRIFIN_DEMO_PRICES.csv'
            AND rp.source_file_hash = l_demo_hash
            AND rp.source_row_id = 990000 + n.n
      );

    INSERT INTO food_prices (
        market_id,
        commodity_id,
        price_date,
        price_rwf,
        price_usd,
        price_flag,
        price_type
    )
    SELECT
        m.market_id,
        c.commodity_id,
        DATE '2025-02-01' + n.n - 1,
        100 + n.n * 10,
        n.n / 10,
        'DEMO',
        'Retail'
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN (
        SELECT market_id,
               ROW_NUMBER() OVER (ORDER BY market_id) AS row_num
        FROM markets
    ) m ON m.row_num = n.n
    JOIN (
        SELECT commodity_id,
               ROW_NUMBER() OVER (ORDER BY commodity_id) AS row_num
        FROM commodities
    ) c ON c.row_num = n.n
    WHERE (SELECT COUNT(*) FROM food_prices) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM food_prices fp
          WHERE fp.market_id = m.market_id
            AND fp.commodity_id = c.commodity_id
            AND fp.price_date = DATE '2025-02-01' + n.n - 1
            AND fp.price_flag = 'DEMO'
      );

    INSERT INTO price_outliers_log (
        price_id, source_row_id, flag_reason
    )
    SELECT
        NULL,
        -(990000 + n),
        'DEMO SEED: synthetic screening record; not a real WFP outlier.'
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5)
    WHERE (SELECT COUNT(*) FROM price_outliers_log) < 5
      AND NOT EXISTS (
          SELECT 1
          FROM price_outliers_log pol
          WHERE pol.source_row_id = -(990000 + n)
            AND pol.flag_reason LIKE 'DEMO SEED:%'
      );

    INSERT INTO harvests (
        farmer_id,
        commodity_id,
        season_code,
        harvest_date,
        quantity_kg,
        listing_price,
        wfp_benchmark_price,
        deviation_flag
    )
    SELECT
        f.farmer_id,
        COALESCE(
            (SELECT c_demo.commodity_id
             FROM commodities c_demo
             WHERE c_demo.commodity_id = 990000 + n.n),
            (SELECT c_maize.commodity_id
             FROM commodities c_maize
             WHERE c_maize.commodity_id = 51),
            (SELECT MIN(c_any.commodity_id) FROM commodities c_any)
        ),
        'DEMO-' || TO_CHAR(n.n, 'FM00'),
        hs.season_start_date,
        100 + n.n * 10,
        300 + n.n * 10,
        310 + n.n * 10,
        CASE WHEN n.n = 5 THEN 'Y' ELSE 'N' END
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN farmers f
      ON f.name = 'DEMO Farmer ' || TO_CHAR(n.n, 'FM00')
    JOIN harvest_seasons hs
      ON hs.season_code = 'DEMO-' || TO_CHAR(n.n, 'FM00')
    WHERE NOT EXISTS (
        SELECT 1
        FROM harvests h
        WHERE h.farmer_id = f.farmer_id
          AND h.season_code = hs.season_code
    );

    INSERT INTO loans (
        farmer_id,
        amount,
        interest_rate,
        status,
        applied_at,
        approved_at
    )
    SELECT
        f.farmer_id,
        5000 + n.n * 1000,
        5 + n.n,
        CASE n.n
            WHEN 1 THEN 'DISBURSED'
            WHEN 2 THEN 'DISBURSED'
            WHEN 3 THEN 'APPROVED'
            WHEN 4 THEN 'PENDING'
            ELSE 'REJECTED'
        END,
        TIMESTAMP '2025-01-10 09:00:00'
            + NUMTODSINTERVAL(n.n, 'DAY'),
        CASE
            WHEN n.n <= 3 THEN
                TIMESTAMP '2025-01-12 09:00:00'
                    + NUMTODSINTERVAL(n.n, 'DAY')
            ELSE NULL
        END
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN farmers f
      ON f.name = 'DEMO Farmer ' || TO_CHAR(n.n, 'FM00')
    WHERE NOT EXISTS (
        SELECT 1
        FROM loans l
        WHERE l.farmer_id = f.farmer_id
          AND l.amount = 5000 + n.n * 1000
          AND l.applied_at = TIMESTAMP '2025-01-10 09:00:00'
              + NUMTODSINTERVAL(n.n, 'DAY')
    );

    INSERT INTO repayments (
        loan_id, amount_paid, payment_date, paid_at
    )
    SELECT
        l.loan_id,
        500 * n.n,
        DATE '2025-03-01' + n.n,
        TIMESTAMP '2025-03-01 12:00:00'
            + NUMTODSINTERVAL(n.n, 'DAY')
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5) n
    JOIN farmers f
      ON f.name = CASE WHEN n.n <= 3
                       THEN 'DEMO Farmer 01'
                       ELSE 'DEMO Farmer 02'
                  END
    JOIN loans l
      ON l.farmer_id = f.farmer_id
     AND l.status = 'DISBURSED'
    WHERE NOT EXISTS (
        SELECT 1
        FROM repayments r
        WHERE r.loan_id = l.loan_id
          AND r.amount_paid = 500 * n.n
          AND r.payment_date = DATE '2025-03-01' + n.n
    );

    INSERT INTO transaction_audit (
        table_name, action, old_values, new_values, changed_by
    )
    SELECT
        'DEMO_SEED',
        'INSERT',
        NULL,
        '{"demo_record":' || TO_CHAR(n) || ',"synthetic":true}',
        'DEMO_SEED_' || TO_CHAR(n, 'FM00')
    FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5)
    WHERE NOT EXISTS (
        SELECT 1
        FROM transaction_audit ta
        WHERE ta.table_name = 'DEMO_SEED'
          AND ta.action = 'INSERT'
          AND ta.changed_by = 'DEMO_SEED_' || TO_CHAR(n, 'FM00')
    );

    MERGE INTO maize_price_predictions target
    USING (
        SELECT
            ADD_MONTHS(DATE '2027-01-01', n - 1) AS forecast_month,
            COALESCE(
                (SELECT c_demo.commodity_id
                 FROM commodities c_demo
                 WHERE c_demo.commodity_id = 990001),
                (SELECT c_maize.commodity_id
                 FROM commodities c_maize
                 WHERE c_maize.commodity_id = 51),
                (SELECT MIN(c_any.commodity_id) FROM commodities c_any)
            ) AS commodity_id,
            'DEMO-SIMULATED' AS model_name,
            400 + n * 10 AS predicted_price_rwf,
            DATE '2026-12-01' AS training_end_month,
            50 AS holdout_mae_rwf,
            60 AS holdout_rmse_rwf,
            10 AS holdout_mape_pct,
            5 AS holdout_observations
        FROM (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 5)
        WHERE (SELECT COUNT(*) FROM maize_price_predictions) < 5
    ) demo
    ON (
        target.forecast_month = demo.forecast_month
        AND target.commodity_id = demo.commodity_id
        AND target.model_name = demo.model_name
        AND target.training_end_month = demo.training_end_month
    )
    WHEN NOT MATCHED THEN
        INSERT (
            forecast_month,
            commodity_id,
            model_name,
            predicted_price_rwf,
            training_end_month,
            holdout_mae_rwf,
            holdout_rmse_rwf,
            holdout_mape_pct,
            holdout_observations
        )
        VALUES (
            demo.forecast_month,
            demo.commodity_id,
            demo.model_name,
            demo.predicted_price_rwf,
            demo.training_end_month,
            demo.holdout_mae_rwf,
            demo.holdout_rmse_rwf,
            demo.holdout_mape_pct,
            demo.holdout_observations
        );

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- Verification: TOTAL_ROWS should be >= 5 for every AgriFin table. Tables
-- already populated with real data have zero DEMO_ROWS and are left unchanged.
SELECT 'PROVINCES' AS table_name, COUNT(*) AS total_rows,
       COUNT(CASE WHEN province_name LIKE 'DEMO Province %' THEN 1 END) AS demo_rows
FROM provinces
UNION ALL
SELECT 'DISTRICTS', COUNT(*),
       COUNT(CASE WHEN district_name LIKE 'DEMO District %' THEN 1 END)
FROM districts
UNION ALL
SELECT 'MARKETS', COUNT(*),
       COUNT(CASE WHEN market_name LIKE 'DEMO Market %' THEN 1 END)
FROM markets
UNION ALL
SELECT 'COMMODITY_CATEGORIES', COUNT(*),
       COUNT(CASE WHEN category_name LIKE 'DEMO Category %' THEN 1 END)
FROM commodity_categories
UNION ALL
SELECT 'COMMODITIES', COUNT(*),
       COUNT(CASE WHEN commodity_name LIKE 'DEMO Maize %' THEN 1 END)
FROM commodities
UNION ALL
SELECT 'FOOD_PRICES', COUNT(*),
       COUNT(CASE WHEN price_flag = 'DEMO' THEN 1 END)
FROM food_prices
UNION ALL
SELECT 'PRICE_OUTLIERS_LOG', COUNT(*),
       COUNT(CASE WHEN flag_reason LIKE 'DEMO SEED:%' THEN 1 END)
FROM price_outliers_log
UNION ALL
SELECT 'FARMERS', COUNT(*),
       COUNT(CASE WHEN name LIKE 'DEMO Farmer %' THEN 1 END)
FROM farmers
UNION ALL
SELECT 'FARMER_PSEUDONYMS', COUNT(*),
       COUNT(CASE WHEN f.name LIKE 'DEMO Farmer %' THEN 1 END)
FROM farmer_pseudonyms fp
JOIN farmers f ON f.farmer_id = fp.farmer_id
UNION ALL
SELECT 'HARVEST_SEASONS', COUNT(*),
       COUNT(CASE WHEN season_code LIKE 'DEMO-%' THEN 1 END)
FROM harvest_seasons
UNION ALL
SELECT 'HARVESTS', COUNT(*),
       COUNT(CASE WHEN f.name LIKE 'DEMO Farmer %' THEN 1 END)
FROM harvests h
JOIN farmers f ON f.farmer_id = h.farmer_id
UNION ALL
SELECT 'LOANS', COUNT(*),
       COUNT(CASE WHEN f.name LIKE 'DEMO Farmer %' THEN 1 END)
FROM loans l
JOIN farmers f ON f.farmer_id = l.farmer_id
UNION ALL
SELECT 'REPAYMENTS', COUNT(*),
       COUNT(CASE WHEN f.name LIKE 'DEMO Farmer %' THEN 1 END)
FROM repayments r
JOIN loans l ON l.loan_id = r.loan_id
JOIN farmers f ON f.farmer_id = l.farmer_id
UNION ALL
SELECT 'TRANSACTION_AUDIT', COUNT(*),
       COUNT(CASE WHEN changed_by LIKE 'DEMO_SEED_%' THEN 1 END)
FROM transaction_audit
UNION ALL
SELECT 'WFP_RAW_PRICES', COUNT(*),
       COUNT(CASE WHEN source_file_name = 'AGRIFIN_DEMO_PRICES.csv' THEN 1 END)
FROM wfp_raw_prices
UNION ALL
SELECT 'WFP_RAW_MARKETS', COUNT(*),
       COUNT(CASE WHEN source_file_name = 'AGRIFIN_DEMO_MARKETS.csv' THEN 1 END)
FROM wfp_raw_markets
UNION ALL
SELECT 'MAIZE_PRICE_PREDICTIONS', COUNT(*),
       COUNT(CASE WHEN model_name = 'DEMO-SIMULATED' THEN 1 END)
FROM maize_price_predictions;
