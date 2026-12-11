SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_add_observation (
    p_country_code   IN VARCHAR2,
    p_indicator_code IN VARCHAR2,
    p_source_id      IN NUMBER,
    p_report_year    IN NUMBER,
    p_value          IN NUMBER
)
IS
    v_country_id   countries.country_id%TYPE;
    v_indicator_id tourism_indicators.indicator_id%TYPE;
    v_count        NUMBER;

BEGIN
    -- Validate observation value
    IF p_value IS NULL OR p_value < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001, 'Invalid observation value.'
        );
    END IF;

    -- Validate reporting year
    IF p_report_year IS NULL
       OR p_report_year < 1995
       OR p_report_year > EXTRACT(YEAR FROM SYSDATE)
       OR p_report_year <> TRUNC(p_report_year) THEN
        RAISE_APPLICATION_ERROR(
            -20002, 'Invalid reporting year.'
        );
    END IF;

    -- Find country
    BEGIN
        SELECT country_id
        INTO v_country_id
        FROM countries
        WHERE country_code = UPPER(p_country_code);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20003, 'Country does not exist.'
            );
    END;

    -- Find tourism indicator
    BEGIN
        SELECT indicator_id
        INTO v_indicator_id
        FROM tourism_indicators
        WHERE indicator_code = UPPER(p_indicator_code);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20004, 'Indicator does not exist.'
            );
    END;

    -- Validate data source
    SELECT COUNT(*)
    INTO v_count
    FROM data_sources
    WHERE source_id = p_source_id;

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20005, 'Data source does not exist.'
        );
    END IF;

    -- Prevent duplicate observations
    SELECT COUNT(*)
    INTO v_count
    FROM tourism_observations
    WHERE country_id = v_country_id
      AND indicator_id = v_indicator_id
      AND report_year = p_report_year;

    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20006, 'Observation already exists.'
        );
    END IF;

    -- Insert valid observation
    INSERT INTO tourism_observations (
        country_id,
        indicator_id,
        source_id,
        report_year,
        observation_value,
        created_at
    )
    VALUES (
        v_country_id,
        v_indicator_id,
        p_source_id,
        p_report_year,
        p_value,
        SYSTIMESTAMP
    );

    DBMS_OUTPUT.PUT_LINE(
        'Observation added successfully.'
    );

EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(
            -20006, 'Observation already exists.'
        );
END;
/

SHOW ERRORS PROCEDURE pr_add_observation;

SELECT source_id, source_name
FROM data_sources;

SAVEPOINT test_observation;

BEGIN
    pr_add_observation(
        'RWA',
        'ST.INT.ARVL',
        1,
        2021,
        1500000
    );
END;
/

BEGIN
    pr_add_observation(
        'RWA',
        'ST.INT.ARVL',
        1,
        2021,
        1500000
    );
END;
/

BEGIN
    pr_add_observation(
        'RWA',
        'ST.INT.ARVL',
        1,
        2021,
        -5000
    );
END;
/

BEGIN
    pr_add_observation(
        'RWA',
        'ST.INT.ARVL',
        1,
        1900,
        1500000
    );
END;
/

BEGIN
    pr_add_observation(
        'XXX',
        'ST.INT.ARVL',
        1,
        2021,
        1500000
    );
END;
/

BEGIN
    pr_add_observation(
        'RWA',
        'INVALID',
        1,
        2021,
        1500000
    );
END;
/

 BEGIN
    pr_add_observation(
        'RWA',
        'ST.INT.ARVL',
        99999,
        2021,
        1500000
    );
END;
/

ROLLBACK TO test_observation;

SELECT COUNT(*) AS total_observations
FROM tourism_observations;


-- ==========================================
-- PROCEDURE 2: UPDATE TOURISM OBSERVATION
-- ==========================================

CREATE OR REPLACE PROCEDURE pr_update_observation(
    p_country_code IN countries.country_code%TYPE,
    p_indicator_code IN tourism_indicators.indicator_code%TYPE,
    p_report_year IN tourism_observations.report_year%TYPE,
    p_new_value IN tourism_observations.observation_value%TYPE
)
IS
    e_observation_not_found EXCEPTION;

BEGIN

    -- Validate the new value
    IF p_new_value IS NULL OR p_new_value < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001, 'Invalid observation value.'
        );
    END IF;

    -- Update the existing observation
    UPDATE tourism_observations
    SET observation_value = p_new_value
    WHERE country_id = (
        SELECT country_id
        FROM countries
        WHERE country_code = UPPER(p_country_code)
    )
    AND indicator_id = (
        SELECT indicator_id
        FROM tourism_indicators
        WHERE indicator_code = UPPER(p_indicator_code)
    )
    AND report_year = p_report_year;

    -- Check whether a record was updated
    IF SQL%ROWCOUNT = 0 THEN
        RAISE e_observation_not_found;
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Observation updated successfully.'
    );

EXCEPTION
    WHEN e_observation_not_found THEN
        RAISE_APPLICATION_ERROR(
            -20007, 'Observation does not exist.'
        );

END;
/

SHOW ERRORS PROCEDURE pr_update_observation;

SET SERVEROUTPUT ON;

SAVEPOINT before_update_test;

-- Check original value


SELECT fn_get_observation(
    'RWA', 'ST.INT.ARVL', 2019
) AS original_value
FROM dual;

-- Update observation
BEGIN
    pr_update_observation(
        'RWA',
        'ST.INT.ARVL',
        2019,
        1700000
    );
END;
/

-- Verify updated value
SELECT fn_get_observation(
    'RWA', 'ST.INT.ARVL', 2019
) AS updated_value
FROM dual;


BEGIN
    pr_update_observation(
        'RWA',
        'ST.INT.ARVL',
        2019,
        -5000
    );
END;
/

BEGIN
    pr_update_observation(
        'XXX',
        'ST.INT.ARVL',
        2019,
        500000
    );
END;
/

ROLLBACK TO before_update_test;

SELECT fn_get_observation(
    'RWA', 'ST.INT.ARVL', 2019
) AS restored_value
FROM dual;

SELECT COUNT(*) AS total_observations
FROM tourism_observations;

SET SERVEROUTPUT ON;

BEGIN
    pr_update_observation(
        'RWA',
        'ST.INT.ARVL',
        2019,
        1634000
    );
END;
/

COMMIT;

SELECT fn_get_observation(
    'RWA', 'ST.INT.ARVL', 2019
) AS restored_value
FROM dual;

SELECT COUNT(*) AS total_observations
FROM tourism_observations;


SELECT fn_get_observation(
    'RWA', 'ST.INT.ARVL', 2019
) AS restored_value
FROM dual;

SELECT COUNT(*) AS total_observations
FROM tourism_observations;

DESC staging_tourism_data;

DESC tourism_observations;

SELECT COUNT(*) AS staging_records
FROM staging_tourism_data;

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
ORDER BY object_name;

SELECT DISTINCT name, type
FROM user_source
WHERE UPPER(text) LIKE '%BULK COLLECT%'
   OR UPPER(text) LIKE '%FORALL%'
ORDER BY name;

CREATE OR REPLACE PROCEDURE pr_country_report(
    p_country_code IN VARCHAR2,
    p_year IN NUMBER
)
IS
    CURSOR c_report IS
        SELECT i.indicator_name,
               o.observation_value
        FROM tourism_observations o
        JOIN countries c
            ON o.country_id = c.country_id
        JOIN tourism_indicators i
            ON o.indicator_id = i.indicator_id
        WHERE c.country_code = UPPER(p_country_code)
          AND o.report_year = p_year;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Country: ' || p_country_code);
    DBMS_OUTPUT.PUT_LINE('Year: ' || p_year);

    FOR rec IN c_report LOOP
        DBMS_OUTPUT.PUT_LINE(
            rec.indicator_name || ': ' ||
            rec.observation_value
        );
    END LOOP;
END;
/

SHOW ERRORS PROCEDURE pr_country_report;

SET SERVEROUTPUT ON;

BEGIN
    pr_country_report('RWA', 2019);
END;
/