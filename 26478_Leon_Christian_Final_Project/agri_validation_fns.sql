-- ============================================================================
-- PHASE 1: Business Validation Functions (Pure Read-Only)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

CREATE OR REPLACE PACKAGE agrifin_validation_fns IS
    -- BR1: Check if farmer is active
    FUNCTION fn_is_active_farmer(p_farmer_id IN farmers.id%TYPE) 
        RETURN BOOLEAN;
    PRAGMA RESTRICT_REFERENCES(fn_is_active_farmer, WNDS, RNPS, WNPS);

    -- BR2: Get WFP average price for market/commodity
    FUNCTION fn_get_wfp_avg_price(
        p_market_id  IN markets.id%TYPE,
        p_commodity  IN commodities.name%TYPE
    ) RETURN clean_wfp_prices.price_rwf%TYPE;
    PRAGMA RESTRICT_REFERENCES(fn_get_wfp_avg_price, WNDS, RNPS, WNPS);

    -- BR3: Calculate max loan amount (50% of last 2 seasons' harvest)
    FUNCTION fn_calc_max_loan(p_farmer_id IN farmers.id%TYPE) 
        RETURN NUMBER;
    PRAGMA RESTRICT_REFERENCES(fn_calc_max_loan, WNDS, RNPS, WNPS);

    -- BR4: Calculate interest rate (base + risk premium, cap 15%)
    FUNCTION fn_calc_interest_rate(p_risk_score IN credit_scores.score%TYPE) 
        RETURN NUMBER;
    PRAGMA RESTRICT_REFERENCES(fn_calc_interest_rate, WNDS, RNPS, WNPS);
END agrifin_validation_fns;
/

CREATE OR REPLACE PACKAGE BODY agrifin_validation_fns IS

    FUNCTION fn_is_active_farmer(p_farmer_id IN farmers.id%TYPE) 
        RETURN BOOLEAN IS
        v_status farmers.status%TYPE;
    BEGIN
        SELECT status INTO v_status 
        FROM farmers 
        WHERE id = p_farmer_id;
        
        RETURN (v_status = 'ACTIVE');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN FALSE;
        WHEN OTHERS THEN RETURN FALSE;
    END fn_is_active_farmer;

    FUNCTION fn_get_wfp_avg_price(
        p_market_id  IN markets.id%TYPE,
        p_commodity  IN commodities.name%TYPE
    ) RETURN clean_wfp_prices.price_rwf%TYPE IS
        v_avg_price clean_wfp_prices.price_rwf%TYPE;
    BEGIN
        SELECT AVG(price_rwf) INTO v_avg_price
        FROM clean_wfp_prices cwp
        JOIN markets m ON cwp.market_id = m.id
        WHERE m.id = p_market_id
          AND UPPER(TRIM(cwp.commodity)) = UPPER(TRIM(p_commodity))
          AND cwp.price_date >= ADD_MONTHS(SYSDATE, -3); -- Last 3 months
        
        RETURN NVL(v_avg_price, 0);
    EXCEPTION
        WHEN OTHERS THEN RETURN 0;
    END fn_get_wfp_avg_price;

    FUNCTION fn_calc_max_loan(p_farmer_id IN farmers.id%TYPE) 
        RETURN NUMBER IS
        v_max_loan NUMBER(12,2);
    BEGIN
        SELECT SUM(harvest_value) * agrifin_constants_pkg.c_max_loan_to_harvest_pct
        INTO v_max_loan
        FROM (
            SELECT h.harvest_value
            FROM harvests h
            WHERE h.farmer_id = p_farmer_id
              AND h.season_year >= EXTRACT(YEAR FROM SYSDATE) - 2
            ORDER BY h.season_year DESC
            FETCH FIRST 2 ROWS ONLY
        );
        
        RETURN NVL(v_max_loan, 0);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 0;
        WHEN OTHERS THEN RETURN 0;
    END fn_calc_max_loan;

    FUNCTION fn_calc_interest_rate(p_risk_score IN credit_scores.score%TYPE) 
        RETURN NUMBER IS
        v_base_rate CONSTANT NUMBER := 0.08; -- 8% base
        v_risk_premium NUMBER;
        v_total_rate NUMBER;
    BEGIN
        -- Risk premium: lower score = higher premium
        v_risk_premium := (100 - NVL(p_risk_score, 50)) / 1000; 
        
        v_total_rate := v_base_rate + v_risk_premium;
        
        -- Cap at maximum allowed rate
        RETURN LEAST(v_total_rate, agrifin_constants_pkg.c_max_interest_rate);
    END fn_calc_interest_rate;

END agrifin_validation_fns;
/