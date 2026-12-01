-- ============================================================================
-- PHASE 1: Business Validation Functions (Pure Read-Only)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

CREATE OR REPLACE PACKAGE agrifin_validation_fns IS
    -- BR1: Check if farmer is active
    FUNCTION fn_is_active_farmer(p_farmer_id IN farmers.farmer_id%TYPE)
        RETURN BOOLEAN;

    -- BR2: Get the latest authorized benchmark or recent WFP average.
    FUNCTION fn_get_benchmark_price(
        p_market_id    IN markets.market_id%TYPE,
        p_commodity_id IN commodities.commodity_id%TYPE
    ) RETURN clean_wfp_prices.price_rwf%TYPE;

    -- BR3: Calculate max loan amount (50% of last 2 seasons' harvest)
    FUNCTION fn_calc_max_loan(p_farmer_id IN farmers.farmer_id%TYPE)
        RETURN NUMBER;

    -- BR4: Calculate interest rate from completed loan history (cap 15%)
    FUNCTION fn_calc_interest_rate(p_farmer_id IN farmers.farmer_id%TYPE)
        RETURN NUMBER;
END agrifin_validation_fns;
/

CREATE OR REPLACE PACKAGE BODY agrifin_validation_fns IS

    FUNCTION fn_is_active_farmer(p_farmer_id IN farmers.farmer_id%TYPE)
        RETURN BOOLEAN IS
        v_status farmers.status%TYPE;
    BEGIN
        SELECT status INTO v_status 
        FROM farmers 
        WHERE farmer_id = p_farmer_id;
        
        RETURN (v_status = 'ACTIVE');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN FALSE;
    END fn_is_active_farmer;

    FUNCTION fn_get_benchmark_price(
        p_market_id    IN markets.market_id%TYPE,
        p_commodity_id IN commodities.commodity_id%TYPE
    ) RETURN clean_wfp_prices.price_rwf%TYPE IS
        v_benchmark_price clean_wfp_prices.price_rwf%TYPE;
    BEGIN
        SELECT benchmark_price
        INTO v_benchmark_price
        FROM (
            SELECT b.price_rwf AS benchmark_price,
                   1 AS source_priority,
                   b.benchmark_date AS observed_on
            FROM market_price_benchmarks b
            WHERE b.market_id = p_market_id
              AND b.commodity_id = p_commodity_id
              AND b.benchmark_date >= ADD_MONTHS(TRUNC(SYSDATE), -3)
              AND b.benchmark_date <= TRUNC(SYSDATE)

            UNION ALL

            SELECT AVG(cwp.price_rwf) AS benchmark_price,
                   2 AS source_priority,
                   MAX(cwp.price_date) AS observed_on
            FROM clean_wfp_prices cwp
            JOIN markets m ON m.wfp_market_id = cwp.market_id
            JOIN commodities c
              ON UPPER(TRIM(c.name)) = UPPER(TRIM(cwp.commodity))
            WHERE m.market_id = p_market_id
              AND c.commodity_id = p_commodity_id
              AND cwp.price_date >= ADD_MONTHS(TRUNC(SYSDATE), -3)
              AND cwp.price_date <= TRUNC(SYSDATE)
            GROUP BY m.market_id, c.commodity_id
        )
        WHERE benchmark_price IS NOT NULL
        ORDER BY source_priority, observed_on DESC
        FETCH FIRST 1 ROW ONLY;

        RETURN v_benchmark_price;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0;
    END fn_get_benchmark_price;

    FUNCTION fn_calc_max_loan(p_farmer_id IN farmers.farmer_id%TYPE)
        RETURN NUMBER IS
        v_max_loan NUMBER(12,2);
    BEGIN
        SELECT SUM(harvest_value) * agrifin_constants_pkg.c_max_loan_to_harvest_pct
        INTO v_max_loan
        FROM (
            SELECT season_year,
                   SUM(h.quantity_kg * h.price_per_kg) AS harvest_value
            FROM harvests h
            WHERE h.farmer_id = p_farmer_id
              AND h.season_year >= EXTRACT(YEAR FROM SYSDATE) - 2
            GROUP BY season_year
            ORDER BY h.season_year DESC
            FETCH FIRST 2 ROWS ONLY
        );
        
        RETURN NVL(v_max_loan, 0);
    END fn_calc_max_loan;

    FUNCTION fn_calc_interest_rate(p_farmer_id IN farmers.farmer_id%TYPE)
        RETURN NUMBER IS
        v_base_rate       NUMBER;
        v_completed_count PLS_INTEGER;
        v_default_count   PLS_INTEGER;
        v_total_rate      NUMBER;
    BEGIN
        SELECT TO_NUMBER(param_value)
        INTO v_base_rate
        FROM system_config
        WHERE param_name = 'BASE_INTEREST_RATE';

        IF v_base_rate < 0
           OR v_base_rate > agrifin_constants_pkg.c_max_interest_rate THEN
            RAISE_APPLICATION_ERROR(
                -20005,
                'BASE_INTEREST_RATE must be between zero and the configured maximum.'
            );
        END IF;

        SELECT COUNT(*),
               COUNT(CASE WHEN status = 'DEFAULTED' THEN 1 END)
        INTO v_completed_count, v_default_count
        FROM loans
        WHERE farmer_id = p_farmer_id
          AND status IN ('CLOSED', 'DEFAULTED');

        v_total_rate := v_base_rate;
        IF v_completed_count > 0 THEN
            v_total_rate := v_base_rate +
                (agrifin_constants_pkg.c_max_interest_rate - v_base_rate) *
                v_default_count / v_completed_count;
        END IF;

        RETURN LEAST(v_total_rate, agrifin_constants_pkg.c_max_interest_rate);
    END fn_calc_interest_rate;

END agrifin_validation_fns;
/