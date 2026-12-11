SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_load_regions
IS
    CURSOR cur_regions IS
        SELECT DISTINCT region
        FROM staging_tourism_data
        WHERE region IS NOT NULL
        ORDER BY region;

    v_count NUMBER := 0;

BEGIN
    FOR rec IN cur_regions LOOP

        INSERT INTO regions (region_name)
        SELECT rec.region
        FROM dual
        WHERE NOT EXISTS (
            SELECT 1
            FROM regions
            WHERE region_name = rec.region
        );

        v_count := v_count + SQL%ROWCOUNT;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Regions inserted: ' || v_count
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(
            'Error loading regions: ' || SQLERRM
        );
        RAISE;
END;
/

SET SERVEROUTPUT ON;

BEGIN
    pr_load_regions;
    COMMIT;
END;
/

SELECT *
FROM regions
ORDER BY region_id;


BEGIN
    pr_load_regions;
    COMMIT;
END;
/

SET SERVEROUTPUT ON;

BEGIN
    pr_load_countries;
    COMMIT;
END;
/

SELECT COUNT(*) AS total_countries
FROM countries;

-- PROCEDURE 2: Load countries

CREATE OR REPLACE PROCEDURE pr_load_countries
IS
    CURSOR cur_countries IS
        SELECT DISTINCT
            s.country_code,
            s.country_name,
            r.region_id,
            s.income_group
        FROM staging_tourism_data s
        JOIN regions r
            ON s.region = r.region_name
        ORDER BY s.country_code;

    v_count NUMBER := 0;

BEGIN
    FOR rec IN cur_countries LOOP

        INSERT INTO countries (
            country_code,
            country_name,
            region_id,
            income_group
        )
        SELECT
            rec.country_code,
            rec.country_name,
            rec.region_id,
            rec.income_group
        FROM dual
        WHERE NOT EXISTS (
            SELECT 1
            FROM countries
            WHERE country_code = rec.country_code
        );

        v_count := v_count + SQL%ROWCOUNT;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Countries inserted: ' || v_count
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(
            'Error loading countries: ' || SQLERRM
        );
        RAISE;
END;
/


SELECT COUNT(*) AS total_countries
FROM countries;



SET SERVEROUTPUT ON;

BEGIN
    pr_load_countries;
    COMMIT;
END;
/

---------------------------------------------------------
SET SERVEROUTPUT ON;

BEGIN
    pr_load_countries;
    COMMIT;
END;
/
---------------------------------------------------------

DESC tourism_observations;

DESC countries;

DESC tourism_indicators;

DESC data_sources;

---------------------------------------------------------
-- PROCEDURE 3: Load tourism observations

CREATE OR REPLACE PROCEDURE pr_load_observations
IS
    v_source_id data_sources.source_id%TYPE;

    CURSOR cur_observations IS
        SELECT c.country_id,
               i.indicator_id,
               s.report_year,
               s.observation_value
        FROM staging_tourism_data s
        JOIN countries c
            ON s.country_code = c.country_code
        JOIN tourism_indicators i
            ON s.indicator_code = i.indicator_code
        WHERE NOT EXISTS (
            SELECT 1
            FROM tourism_observations o
            WHERE o.country_id = c.country_id
              AND o.indicator_id = i.indicator_id
              AND o.report_year = s.report_year
        );

    TYPE t_country IS TABLE OF
        tourism_observations.country_id%TYPE;

    TYPE t_indicator IS TABLE OF
        tourism_observations.indicator_id%TYPE;

    TYPE t_year IS TABLE OF
        tourism_observations.report_year%TYPE;

    TYPE t_value IS TABLE OF
        tourism_observations.observation_value%TYPE;

    v_countries  t_country;
    v_indicators t_indicator;
    v_years      t_year;
    v_values     t_value;

    v_count NUMBER := 0;

BEGIN
    SELECT source_id
    INTO v_source_id
    FROM data_sources
    WHERE source_name =
        'World Bank - World Development Indicators';

    OPEN cur_observations;

    LOOP
        FETCH cur_observations BULK COLLECT INTO
            v_countries,
            v_indicators,
            v_years,
            v_values
        LIMIT 1000;

        EXIT WHEN v_countries.COUNT = 0;

        FORALL i IN 1 .. v_countries.COUNT
            INSERT INTO tourism_observations (
                country_id,
                indicator_id,
                source_id,
                report_year,
                observation_value,
                created_at
            )
            VALUES (
                v_countries(i),
                v_indicators(i),
                v_source_id,
                v_years(i),
                v_values(i),
                SYSTIMESTAMP
            );

        v_count := v_count + SQL%ROWCOUNT;

    END LOOP;

    CLOSE cur_observations;

    DBMS_OUTPUT.PUT_LINE(
        'Observations inserted: ' || v_count
    );

EXCEPTION
    WHEN OTHERS THEN
        IF cur_observations%ISOPEN THEN
            CLOSE cur_observations;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Error loading observations: ' || SQLERRM
        );

        RAISE;
END;
/
----------------------------------------------
SHOW ERRORS PROCEDURE pr_load_observations;

----------------------------------------------


SET SERVEROUTPUT ON;

BEGIN
    pr_load_observations;
    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

SELECT COUNT(*) AS total_observations
FROM tourism_observations;

SELECT
    (SELECT COUNT(*)
     FROM staging_tourism_data) AS staging_records,

    (SELECT COUNT(*)
     FROM tourism_observations) AS main_records
FROM dual;



BEGIN
    pr_load_observations;
    COMMIT;
END;
/


-- PROCEDURE 4: Process the entire dataset

CREATE OR REPLACE PROCEDURE pr_process_dataset
IS
BEGIN
    DBMS_OUTPUT.PUT_LINE('Starting data processing...');

    pr_load_regions;

    pr_load_countries;

    pr_load_observations;

    DBMS_OUTPUT.PUT_LINE('Data processing completed successfully.');

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(
            'Data processing failed: ' || SQLERRM
        );

        RAISE;
END;
/

SHOW ERRORS PROCEDURE pr_process_dataset;

SET SERVEROUTPUT ON;

BEGIN
    pr_process_dataset;
    COMMIT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/


SELECT 'REGIONS' AS table_name,
       COUNT(*) AS total_records
FROM regions

UNION ALL

SELECT 'COUNTRIES', COUNT(*)
FROM countries

UNION ALL

SELECT 'TOURISM_OBSERVATIONS', COUNT(*)
FROM tourism_observations;