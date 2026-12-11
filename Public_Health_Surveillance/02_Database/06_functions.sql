-- PHDS PL/SQL FUNCTIONS

SET SERVEROUTPUT ON;

-- 1. Calculate total reported cases

CREATE OR REPLACE FUNCTION fn_total_cases (
    p_country_id IN NUMBER,
    p_disease_id IN NUMBER,
    p_batch_id IN NUMBER
)
RETURN NUMBER
IS
    v_total_cases NUMBER;
BEGIN
    SELECT SUM(cases)
    INTO v_total_cases
    FROM surveillance_records
    WHERE country_id = p_country_id
      AND disease_id = p_disease_id
      AND batch_id = p_batch_id;

    RETURN v_total_cases;
END;
/

SHOW ERRORS FUNCTION fn_total_cases;

-- 2. Calculate total reported deaths

CREATE OR REPLACE FUNCTION fn_total_deaths (
    p_country_id IN NUMBER,
    p_disease_id IN NUMBER,
    p_batch_id IN NUMBER
)
RETURN NUMBER
IS
    v_total_deaths NUMBER;
BEGIN
    SELECT SUM(deaths)
    INTO v_total_deaths
    FROM surveillance_records
    WHERE country_id = p_country_id
      AND disease_id = p_disease_id
      AND batch_id = p_batch_id;

    RETURN v_total_deaths;
END;
/

SHOW ERRORS FUNCTION fn_total_deaths;

-- 3. Calculate case fatality rate

CREATE OR REPLACE FUNCTION fn_mortality_rate (
    p_country_id IN NUMBER,
    p_disease_id IN NUMBER,
    p_batch_id IN NUMBER
)
RETURN NUMBER
IS
    v_cases NUMBER;
    v_deaths NUMBER;
BEGIN
    v_cases := fn_total_cases(
        p_country_id,
        p_disease_id,
        p_batch_id
    );

    v_deaths := fn_total_deaths(
        p_country_id,
        p_disease_id,
        p_batch_id
    );

    IF v_cases IS NULL OR v_cases = 0
       OR v_deaths IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN ROUND((v_deaths / v_cases) * 100, 2);
END;
/

SHOW ERRORS FUNCTION fn_mortality_rate;

-- 4. Classify reported case levels

CREATE OR REPLACE FUNCTION fn_risk_level (
    p_cases IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
    IF p_cases IS NULL OR p_cases < 0 THEN
        RETURN 'UNKNOWN';

    ELSIF p_cases >= 1000 THEN
        RETURN 'CRITICAL';

    ELSIF p_cases >= 500 THEN
        RETURN 'HIGH';

    ELSIF p_cases >= 100 THEN
        RETURN 'MODERATE';

    ELSE
        RETURN 'LOW';
    END IF;
END;
/

SHOW ERRORS FUNCTION fn_risk_level;

-- 5. Count health facilities by country

CREATE OR REPLACE FUNCTION fn_facility_count (
    p_country_id IN NUMBER
)
RETURN NUMBER
IS
    v_total_facilities NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_total_facilities
    FROM health_facilities
    WHERE country_id = p_country_id;

    RETURN v_total_facilities;
END;
/

SHOW ERRORS FUNCTION fn_facility_count;

-- 6. Determine disease trend

CREATE OR REPLACE FUNCTION fn_disease_trend (
    p_country_id IN NUMBER,
    p_disease_id IN NUMBER,
    p_batch_id IN NUMBER
)
RETURN VARCHAR2
IS
    v_current_cases NUMBER;
    v_previous_cases NUMBER;
BEGIN
    SELECT
        MAX(CASE WHEN rn = 1 THEN cases END),
        MAX(CASE WHEN rn = 2 THEN cases END)
    INTO v_current_cases, v_previous_cases
    FROM (
        SELECT cases,
               ROW_NUMBER() OVER (
                   ORDER BY report_date DESC, record_id DESC
               ) AS rn
        FROM surveillance_records
        WHERE country_id = p_country_id
          AND disease_id = p_disease_id
          AND batch_id = p_batch_id
    )
    WHERE rn <= 2;

    IF v_current_cases IS NULL
       OR v_previous_cases IS NULL THEN
        RETURN 'INSUFFICIENT DATA';

    ELSIF v_current_cases > v_previous_cases THEN
        RETURN 'INCREASING';

    ELSIF v_current_cases < v_previous_cases THEN
        RETURN 'DECREASING';

    ELSE
        RETURN 'STABLE';
    END IF;
END;
/

SHOW ERRORS FUNCTION fn_disease_trend;