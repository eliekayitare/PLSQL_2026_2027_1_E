CREATE OR REPLACE VIEW v_ai_food_prices AS
SELECT
    TRUNC(fp.price_date, 'MM') AS price_month,
    p.province_name,
    cc.category_name,
    c.commodity_name,
    c.unit,
    c.unit_type,
    c.is_non_comparable,
    fp.price_type,
    COUNT(*) AS observation_count,
    ROUND(AVG(fp.price_rwf), 2) AS average_price_rwf,
    ROUND(MEDIAN(fp.price_rwf), 2) AS median_price_rwf,
    MIN(fp.price_rwf) AS min_price_rwf,
    MAX(fp.price_rwf) AS max_price_rwf
FROM food_prices fp
JOIN markets m ON m.market_id = fp.market_id
JOIN districts d ON d.district_id = m.district_id
JOIN provinces p ON p.province_id = d.province_id
JOIN commodities c ON c.commodity_id = fp.commodity_id
JOIN commodity_categories cc ON cc.category_id = c.category_id
GROUP BY
    TRUNC(fp.price_date, 'MM'),
    p.province_name,
    cc.category_name,
    c.commodity_name,
    c.unit,
    c.unit_type,
    c.is_non_comparable,
    fp.price_type;

CREATE OR REPLACE VIEW v_ai_markets AS
SELECT
    p.province_name,
    d.district_name,
    COUNT(DISTINCT m.market_id) AS registered_market_count,
    COUNT(DISTINCT CASE
        WHEN fp.price_id IS NOT NULL THEN m.market_id
    END) AS markets_with_price_observations,
    COUNT(fp.price_id) AS price_observation_count
FROM provinces p
JOIN districts d ON d.province_id = p.province_id
JOIN markets m ON m.district_id = d.district_id
LEFT JOIN food_prices fp ON fp.market_id = m.market_id
GROUP BY p.province_name, d.district_name;

CREATE OR REPLACE VIEW v_ai_screening_summary AS
SELECT
    flag_reason,
    COUNT(*) AS log_entry_count,
    COUNT(DISTINCT source_row_id) AS distinct_source_rows,
    MIN(loaded_at) AS first_logged_at,
    MAX(loaded_at) AS last_logged_at
FROM price_outliers_log
GROUP BY flag_reason;

CREATE OR REPLACE VIEW v_ai_maize_predictions AS
SELECT
    mp.forecast_month,
    c.commodity_name,
    c.unit,
    mp.model_name,
    mp.predicted_price_rwf,
    mp.training_end_month,
    mp.holdout_mae_rwf,
    mp.holdout_rmse_rwf,
    mp.holdout_mape_pct,
    mp.holdout_observations,
    mp.generated_at
FROM maize_price_predictions mp
JOIN commodities c ON c.commodity_id = mp.commodity_id
WHERE mp.commodity_id = 51
GROUP BY
    mp.forecast_month,
    c.commodity_name,
    c.unit,
    mp.model_name,
    mp.predicted_price_rwf,
    mp.training_end_month,
    mp.holdout_mae_rwf,
    mp.holdout_rmse_rwf,
    mp.holdout_mape_pct,
    mp.holdout_observations,
    mp.generated_at;

CREATE OR REPLACE VIEW v_ai_market_intelligence AS
SELECT
    'ACTUAL' AS record_type,
    price_month,
    'PROVINCE' AS geography_level,
    province_name AS geography_name,
    category_name,
    commodity_name,
    unit,
    price_type,
    observation_count,
    average_price_rwf,
    median_price_rwf,
    CAST(NULL AS VARCHAR2(40)) AS model_name,
    CAST(NULL AS NUMBER(12,2)) AS predicted_price_rwf,
    CAST(NULL AS DATE) AS training_end_month,
    CAST(NULL AS NUMBER(12,2)) AS holdout_mae_rwf,
    CAST(NULL AS NUMBER(12,2)) AS holdout_rmse_rwf,
    CAST(NULL AS NUMBER(8,4)) AS holdout_mape_pct
FROM v_ai_food_prices
WHERE price_month >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -6)
UNION ALL
SELECT
    'FORECAST',
    forecast_month,
    'NATIONAL',
    'Rwanda',
    CAST(NULL AS VARCHAR2(100)),
    commodity_name,
    unit,
    CAST(NULL AS VARCHAR2(20)),
    CAST(0 AS NUMBER),
    CAST(NULL AS NUMBER(12,2)),
    CAST(NULL AS NUMBER(12,2)),
    model_name,
    predicted_price_rwf,
    training_end_month,
    holdout_mae_rwf,
    holdout_rmse_rwf,
    holdout_mape_pct
FROM v_ai_maize_predictions;

CREATE OR REPLACE VIEW v_ai_farmer_eligibility AS
WITH ranked_seasons AS (
    SELECT
        season_code,
        season_start_date,
        season_end_date,
        DENSE_RANK() OVER (ORDER BY season_start_date DESC) AS season_rank
    FROM harvest_seasons
),
recent_harvests AS (
    SELECT
        h.farmer_id,
        COUNT(DISTINCT h.season_code) AS recent_season_count,
        COUNT(h.harvest_id) AS recent_harvest_count,
        COUNT(h.wfp_benchmark_price) AS benchmarked_harvest_count,
        SUM(h.quantity_kg * h.wfp_benchmark_price)
            AS two_season_benchmark_value_rwf,
        SUM(CASE
            WHEN h.commodity_id = 51 THEN 1
            ELSE 0
        END) AS maize_harvest_count,
        SUM(CASE
            WHEN h.commodity_id = 51 THEN h.quantity_kg * h.wfp_benchmark_price
        END) AS two_season_maize_value_rwf
    FROM harvests h
    JOIN ranked_seasons rs ON rs.season_code = h.season_code
    WHERE rs.season_rank <= 2
      AND h.harvest_date BETWEEN rs.season_start_date AND rs.season_end_date
    GROUP BY h.farmer_id
),
loan_summary AS (
    SELECT
        farmer_id,
        COUNT(*) AS loan_count,
        SUM(CASE
            WHEN status IN ('PENDING', 'APPROVED', 'DISBURSED') THEN 1
            ELSE 0
        END) AS active_loan_count,
        SUM(CASE
            WHEN status IN ('PENDING', 'APPROVED', 'DISBURSED') THEN amount
            ELSE 0
        END) AS active_loan_amount_rwf
    FROM loans
    GROUP BY farmer_id
),
repayment_summary AS (
    SELECT
        l.farmer_id,
        COUNT(r.repayment_id) AS repayment_count,
        SUM(r.amount_paid) AS total_repaid_rwf
    FROM loans l
    LEFT JOIN repayments r ON r.loan_id = l.loan_id
    GROUP BY l.farmer_id
)
SELECT
    LOWER(RAWTOHEX(fpseud.pseudonym_id)) AS farmer_token,
    f.status AS farmer_status,
    NVL(ls.loan_count, 0) AS loan_count,
    NVL(ls.active_loan_count, 0) AS active_loan_count,
    NVL(ls.active_loan_amount_rwf, 0) AS active_loan_principal_rwf,
    NVL(rs.repayment_count, 0) AS repayment_count,
    NVL(rs.total_repaid_rwf, 0) AS total_repaid_rwf,
    NVL(rh.recent_season_count, 0) AS recent_season_count,
    NVL(rh.recent_harvest_count, 0) AS recent_harvest_count,
    NVL(rh.benchmarked_harvest_count, 0) AS benchmarked_harvest_count,
    NVL(rh.two_season_benchmark_value_rwf, 0)
        AS two_season_benchmark_value_rwf,
    ROUND(NVL(rh.two_season_benchmark_value_rwf, 0) * 0.50, 2)
        AS indicative_max_loan_rwf,
    NVL(rh.maize_harvest_count, 0) AS maize_harvest_count,
    NVL(rh.two_season_maize_value_rwf, 0)
        AS two_season_maize_value_rwf,
    ROUND(NVL(rh.two_season_maize_value_rwf, 0) * 0.50, 2)
        AS indicative_maize_loan_cap_rwf
FROM farmers f
JOIN farmer_pseudonyms fpseud ON fpseud.farmer_id = f.farmer_id
LEFT JOIN recent_harvests rh ON rh.farmer_id = f.farmer_id
LEFT JOIN loan_summary ls ON ls.farmer_id = f.farmer_id
LEFT JOIN repayment_summary rs ON rs.farmer_id = f.farmer_id
GROUP BY
    LOWER(RAWTOHEX(fpseud.pseudonym_id)),
    f.status,
    NVL(ls.loan_count, 0),
    NVL(ls.active_loan_count, 0),
    NVL(ls.active_loan_amount_rwf, 0),
    NVL(rs.repayment_count, 0),
    NVL(rs.total_repaid_rwf, 0),
    NVL(rh.recent_season_count, 0),
    NVL(rh.recent_harvest_count, 0),
    NVL(rh.benchmarked_harvest_count, 0),
    NVL(rh.two_season_benchmark_value_rwf, 0),
    NVL(rh.maize_harvest_count, 0),
    NVL(rh.two_season_maize_value_rwf, 0);

CREATE OR REPLACE VIEW v_ai_district_loan_portfolio AS
SELECT
    district_name,
    loan_count,
    approved_principal_rwf,
    outstanding_balance_rwf,
    defaulted_loan_count,
    disbursed_loan_default_rate_pct
FROM v_district_loan_portfolio;

CREATE OR REPLACE VIEW v_ai_business_rules AS
SELECT
    'BR1' AS rule_id,
    'Only ACTIVE farmers may apply for a loan' AS policy_description,
    'farmer_status = ACTIVE' AS policy_parameter,
    'PL/SQL ENFORCEMENT SCRIPTS PREPARED; VERIFY LIVE OBJECTS'
        AS implementation_status
FROM dual
UNION ALL
SELECT
    'BR2',
    'Harvest listing price must be within 20 percent of the WFP benchmark',
    '0.80 <= listing_price / wfp_benchmark_price <= 1.20',
    'PL/SQL ENFORCEMENT SCRIPTS PREPARED; VERIFY LIVE OBJECTS'
FROM dual
UNION ALL
SELECT
    'BR3',
    'Maximum loan is 50 percent of benchmarked harvest value in the two most recent configured seasons',
    'loan_amount <= 0.50 * two_season_benchmark_value_rwf',
    'PL/SQL ENFORCEMENT SCRIPTS PREPARED; VERIFY LIVE OBJECTS'
FROM dual
UNION ALL
SELECT
    'BR4',
    'Loan interest rate must not exceed 15 percent',
    'interest_rate <= 15',
    'PL/SQL ENFORCEMENT SCRIPTS PREPARED; VERIFY LIVE OBJECTS'
FROM dual;
