CREATE OR REPLACE FUNCTION fn_growth_rate (
    p_previous_value IN NUMBER,
    p_current_value IN NUMBER
)
RETURN NUMBER
IS
BEGIN
    IF p_previous_value IS NULL
       OR p_current_value IS NULL
       OR p_previous_value = 0 THEN
        RETURN NULL;
    END IF;

    RETURN ROUND(
        ((p_current_value - p_previous_value)
        / p_previous_value) * 100, 2
    );
END;
/

SHOW ERRORS FUNCTION fn_growth_rate;


SELECT fn_growth_rate(100000, 150000) AS growth_rate
FROM dual;

SELECT fn_growth_rate(150000, 100000) AS decline_rate
FROM dual;

SELECT fn_growth_rate(100000, 100000) AS no_growth
FROM dual;

SELECT fn_growth_rate(0, 100000) AS invalid_growth
FROM dual;


-- Test growth rate using Rwanda's tourism data

SELECT
    c.country_name,
    p.report_year AS previous_year,
    n.report_year AS current_year,
    p.observation_value AS previous_arrivals,
    n.observation_value AS current_arrivals,
    fn_growth_rate(
        p.observation_value,
        n.observation_value
    ) AS growth_rate
FROM tourism_observations p
JOIN tourism_observations n
    ON p.country_id = n.country_id
    AND p.indicator_id = n.indicator_id
    AND n.report_year = p.report_year + 1
JOIN countries c
    ON p.country_id = c.country_id
JOIN tourism_indicators i
    ON p.indicator_id = i.indicator_id
WHERE c.country_code = 'RWA'
AND i.indicator_code = 'ST.INT.ARVL'
ORDER BY n.report_year;


-- FUNCTION 2: Calculate revenue per arrival

CREATE OR REPLACE FUNCTION fn_revenue_per_arrival (
    p_revenue IN NUMBER,
    p_arrivals IN NUMBER
)
RETURN NUMBER
IS
BEGIN
    IF p_revenue IS NULL
       OR p_arrivals IS NULL
       OR p_arrivals <= 0
       OR p_revenue < 0 THEN
        RETURN NULL;
    END IF;

    RETURN ROUND(p_revenue / p_arrivals, 2);
END;
/

SHOW ERRORS FUNCTION fn_revenue_per_arrival;

SELECT fn_revenue_per_arrival(50000000, 100000)
       AS revenue_per_arrival
FROM dual;

SELECT fn_revenue_per_arrival(200000000, 500000)
       AS revenue_per_arrival
FROM dual;

SELECT fn_revenue_per_arrival(50000000, 0)
       AS invalid_result
FROM dual;

SELECT
    c.country_name,
    a.report_year,
    a.observation_value AS total_arrivals,
    r.observation_value AS tourism_revenue,
    fn_revenue_per_arrival(
        r.observation_value,
        a.observation_value
    ) AS revenue_per_arrival
FROM tourism_observations a
JOIN tourism_observations r
    ON a.country_id = r.country_id
    AND a.report_year = r.report_year
JOIN countries c
    ON a.country_id = c.country_id
JOIN tourism_indicators i1
    ON a.indicator_id = i1.indicator_id
JOIN tourism_indicators i2
    ON r.indicator_id = i2.indicator_id
WHERE c.country_code = 'RWA'
AND i1.indicator_code = 'ST.INT.ARVL'
AND i2.indicator_code = 'ST.INT.RCPT.CD'
ORDER BY a.report_year;


-- FUNCTION 3: Retrieve a tourism observation

CREATE OR REPLACE FUNCTION fn_get_observation (
    p_country_code IN countries.country_code%TYPE,
    p_indicator_code IN tourism_indicators.indicator_code%TYPE,
    p_report_year IN tourism_observations.report_year%TYPE
)
RETURN NUMBER
IS
    v_value tourism_observations.observation_value%TYPE;
BEGIN
    SELECT o.observation_value
    INTO v_value
    FROM tourism_observations o
    JOIN countries c
        ON o.country_id = c.country_id
    JOIN tourism_indicators i
        ON o.indicator_id = i.indicator_id
    WHERE c.country_code = UPPER(TRIM(p_country_code))
    AND i.indicator_code = UPPER(TRIM(p_indicator_code))
    AND o.report_year = p_report_year;

    RETURN v_value;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

SHOW ERRORS FUNCTION fn_get_observation;

SELECT fn_get_observation(
    'RWA', 'ST.INT.ARVL', 2019
) AS total_arrivals
FROM dual;

SELECT fn_get_observation(
    'RWA', 'ST.INT.RCPT.CD', 2018
) AS tourism_revenue
FROM dual;

SELECT fn_get_observation(
    'XXX', 'ST.INT.ARVL', 2019
) AS invalid_country
FROM dual;

SELECT fn_get_observation(
    'RWA', 'ST.INT.ARVL', 2030
) AS unavailable_data
FROM dual;


-- FUNCTION 4: Calculate tourism balance

CREATE OR REPLACE FUNCTION fn_tourism_balance (
    p_revenue IN NUMBER,
    p_expenditure IN NUMBER
)
RETURN NUMBER
IS
BEGIN
    IF p_revenue IS NULL OR p_expenditure IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN ROUND(p_revenue - p_expenditure, 2);
END;
/

SHOW ERRORS FUNCTION fn_tourism_balance;

SELECT fn_tourism_balance(500000000, 300000000)
AS tourism_surplus
FROM dual;

SELECT fn_tourism_balance(300000000, 500000000)
AS tourism_deficit
FROM dual;

SELECT fn_tourism_balance(500000000, 500000000)
AS balanced_tourism
FROM dual;

SELECT fn_tourism_balance(500000000, NULL)
AS invalid_balance
FROM dual;

SELECT
    'Rwanda' AS country_name,
    2019 AS report_year,

    fn_get_observation(
        'RWA', 'ST.INT.RCPT.CD', 2019
    ) AS tourism_revenue,

    fn_get_observation(
        'RWA', 'ST.INT.XPND.CD', 2019
    ) AS tourism_expenditure,

    fn_tourism_balance(
        fn_get_observation('RWA', 'ST.INT.RCPT.CD', 2019),
        fn_get_observation('RWA', 'ST.INT.XPND.CD', 2019)
    ) AS tourism_balance

FROM dual;


-- FUNCTION 5: Classify tourism growth status

CREATE OR REPLACE FUNCTION fn_growth_status (
    p_growth_rate IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
    RETURN CASE
        WHEN p_growth_rate IS NULL THEN 'NO DATA'
        WHEN p_growth_rate > 0 THEN 'GROWTH'
        WHEN p_growth_rate < 0 THEN 'DECLINE'
        ELSE 'STABLE'
    END;
END;
/

SHOW ERRORS FUNCTION fn_growth_status;


    -- Test 1: Positive growth
    SELECT fn_growth_status(15.5)
    AS growth_status FROM dual;
    
    -- Test 2: Negative growth
    SELECT fn_growth_status(-10.5)
    AS decline_status FROM dual;
    
    -- Test 3: No growth
    SELECT fn_growth_status(0)
    AS stable_status FROM dual;
    
    -- Test 4: Missing data
    SELECT fn_growth_status(NULL)
    AS missing_status FROM dual;
    
    SELECT
    c.country_name,
    p.report_year AS previous_year,
    n.report_year AS current_year,
    p.observation_value AS previous_arrivals,
    n.observation_value AS current_arrivals,

    fn_growth_rate(
        p.observation_value,
        n.observation_value
    ) AS growth_rate,

    fn_growth_status(
        fn_growth_rate(
            p.observation_value,
            n.observation_value
        )
    ) AS growth_status

FROM tourism_observations p
JOIN tourism_observations n
    ON p.country_id = n.country_id
    AND p.indicator_id = n.indicator_id
    AND n.report_year = p.report_year + 1
JOIN countries c
    ON p.country_id = c.country_id
JOIN tourism_indicators i
    ON p.indicator_id = i.indicator_id
WHERE c.country_code = 'RWA'
AND i.indicator_code = 'ST.INT.ARVL'
ORDER BY n.report_year;