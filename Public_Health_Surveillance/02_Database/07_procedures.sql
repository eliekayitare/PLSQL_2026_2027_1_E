-- PHDS PL/SQL PROCEDURES

SET SERVEROUTPUT ON;

-- 1. Generate country health summary

CREATE OR REPLACE PROCEDURE pr_country_summary (
    p_country_code IN VARCHAR2
)
IS
    v_country_id NUMBER;
    v_country_name VARCHAR2(200);
    v_region VARCHAR2(100);
    v_facilities NUMBER;
    v_diseases NUMBER;
    v_records NUMBER;
BEGIN
    SELECT country_id, country_name, region_name
    INTO v_country_id, v_country_name, v_region
    FROM countries
    WHERE country_code = UPPER(TRIM(p_country_code));

    v_facilities := fn_facility_count(v_country_id);

    SELECT COUNT(DISTINCT disease_id), COUNT(*)
    INTO v_diseases, v_records
    FROM surveillance_records
    WHERE country_id = v_country_id;

    DBMS_OUTPUT.PUT_LINE('COUNTRY HEALTH SUMMARY');
    DBMS_OUTPUT.PUT_LINE('--------------------------');
    DBMS_OUTPUT.PUT_LINE('Country: ' || v_country_name);
    DBMS_OUTPUT.PUT_LINE('Region: ' || v_region);
    DBMS_OUTPUT.PUT_LINE('Health Facilities: ' || v_facilities);
    DBMS_OUTPUT.PUT_LINE('Diseases Recorded: ' || v_diseases);
    DBMS_OUTPUT.PUT_LINE('Surveillance Records: ' || v_records);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20001, 'Country not found.'
        );
END;
/

SHOW ERRORS PROCEDURE pr_country_summary;

-- 2. Generate disease summary

CREATE OR REPLACE PROCEDURE pr_disease_summary (
    p_country_code IN VARCHAR2,
    p_disease_name IN VARCHAR2,
    p_batch_id IN NUMBER
)
IS
    v_country_id NUMBER;
    v_disease_id NUMBER;
    v_cases NUMBER;
    v_deaths NUMBER;
    v_mortality NUMBER;
    v_trend VARCHAR2(50);
BEGIN
    SELECT country_id
    INTO v_country_id
    FROM countries
    WHERE country_code = UPPER(TRIM(p_country_code));

    SELECT disease_id
    INTO v_disease_id
    FROM diseases
    WHERE UPPER(disease_name) = UPPER(TRIM(p_disease_name));

    v_cases := fn_total_cases(
        v_country_id, v_disease_id, p_batch_id
    );

    v_deaths := fn_total_deaths(
        v_country_id, v_disease_id, p_batch_id
    );

    v_mortality := fn_mortality_rate(
        v_country_id, v_disease_id, p_batch_id
    );

    v_trend := fn_disease_trend(
        v_country_id, v_disease_id, p_batch_id
    );

    DBMS_OUTPUT.PUT_LINE('DISEASE HEALTH SUMMARY');
    DBMS_OUTPUT.PUT_LINE('--------------------------');
    DBMS_OUTPUT.PUT_LINE('Country Code: ' || UPPER(p_country_code));
    DBMS_OUTPUT.PUT_LINE('Disease: ' || UPPER(p_disease_name));
    DBMS_OUTPUT.PUT_LINE('Dataset Batch: ' || p_batch_id);
    DBMS_OUTPUT.PUT_LINE('Total Cases: ' || NVL(TO_CHAR(v_cases), 'N/A'));
    DBMS_OUTPUT.PUT_LINE('Total Deaths: ' || NVL(TO_CHAR(v_deaths), 'N/A'));
    DBMS_OUTPUT.PUT_LINE('Case Fatality (%): ' || NVL(TO_CHAR(v_mortality), 'N/A'));
    DBMS_OUTPUT.PUT_LINE('Case Level: ' || fn_risk_level(v_cases));
    DBMS_OUTPUT.PUT_LINE('Disease Trend: ' || v_trend);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20002, 'Country or disease not found.'
        );
END;
/

SHOW ERRORS PROCEDURE pr_disease_summary;

-- 3. Generate historical outbreak alerts

CREATE OR REPLACE PROCEDURE pr_generate_alerts (
    p_batch_id IN NUMBER
)
IS
    v_alert_count NUMBER;
BEGIN
    INSERT INTO outbreak_alerts (
        country_id,
        disease_id,
        alert_date,
        alert_level,
        observed_cases,
        threshold_cases,
        description,
        status
    )
    SELECT
        s.country_id,
        s.disease_id,
        CAST(s.report_date AS TIMESTAMP),
        CASE
            WHEN fn_risk_level(s.cases) = 'MODERATE'
            THEN 'MEDIUM'
            ELSE fn_risk_level(s.cases)
        END,
        s.cases,
        CASE
            WHEN s.cases >= 1000 THEN 1000
            WHEN s.cases >= 500 THEN 500
            ELSE 100
        END,
        'Historical demonstration alert - Batch: '
        || s.batch_id || ' - Record: ' || s.record_id,
        'OPEN'
    FROM surveillance_records s
    WHERE s.batch_id = p_batch_id
      AND s.cases >= 100
      AND s.period_type IN ('DAILY', 'WEEKLY')
      AND NOT EXISTS (
          SELECT 1
          FROM outbreak_alerts a
          WHERE a.description =
              'Historical demonstration alert - Batch: '
              || s.batch_id || ' - Record: ' || s.record_id
      );

    v_alert_count := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE('OUTBREAK ALERT GENERATION');
    DBMS_OUTPUT.PUT_LINE('----------------------------');
    DBMS_OUTPUT.PUT_LINE('Dataset Batch: ' || p_batch_id);
    DBMS_OUTPUT.PUT_LINE('New Alerts Generated: ' || v_alert_count);
END;
/

SHOW ERRORS PROCEDURE pr_generate_alerts;

-- 4. Submit weekly surveillance report

CREATE OR REPLACE PROCEDURE pr_weekly_report (
    p_facility_id IN NUMBER,
    p_disease_id IN NUMBER,
    p_submitted_by IN NUMBER,
    p_week_start IN DATE,
    p_suspected_cases IN NUMBER,
    p_confirmed_cases IN NUMBER,
    p_deaths IN NUMBER,
    p_recovered_cases IN NUMBER DEFAULT 0
)
IS
    v_report_id NUMBER;
BEGIN

    IF p_week_start IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20003, 'Reporting week is required.'
        );
    END IF;

    IF p_suspected_cases IS NULL
       OR p_confirmed_cases IS NULL
       OR p_recovered_cases IS NULL
       OR p_deaths IS NULL
       OR p_suspected_cases < 0
       OR p_confirmed_cases < 0
       OR p_recovered_cases < 0
       OR p_deaths < 0
       OR p_suspected_cases <> TRUNC(p_suspected_cases)
       OR p_confirmed_cases <> TRUNC(p_confirmed_cases)
       OR p_recovered_cases <> TRUNC(p_recovered_cases)
       OR p_deaths <> TRUNC(p_deaths)
    THEN
        RAISE_APPLICATION_ERROR(
            -20004, 'Case counts must be non-negative integers.'
        );
    END IF;

    IF p_recovered_cases + p_deaths > p_confirmed_cases THEN
        RAISE_APPLICATION_ERROR(
            -20021,
            'Recoveries and deaths cannot exceed confirmed cases.'
        );
    END IF;

    INSERT INTO weekly_reports (
        facility_id,
        disease_id,
        submitted_by,
        week_start,
        suspected_cases,
        confirmed_cases,
        recovered_cases,
        deaths,
        status,
        submitted_at
    )
    VALUES (
        p_facility_id,
        p_disease_id,
        p_submitted_by,
        TRUNC(p_week_start, 'IW'),
        p_suspected_cases,
        p_confirmed_cases,
        p_recovered_cases,
        p_deaths,
        'PENDING',
        SYSTIMESTAMP
    )
    RETURNING report_id INTO v_report_id;

    DBMS_OUTPUT.PUT_LINE('WEEKLY REPORT SUBMITTED');
    DBMS_OUTPUT.PUT_LINE('--------------------------');
    DBMS_OUTPUT.PUT_LINE('Report ID: ' || v_report_id);
    DBMS_OUTPUT.PUT_LINE('Facility ID: ' || p_facility_id);
    DBMS_OUTPUT.PUT_LINE('Suspected Cases: ' || p_suspected_cases);
    DBMS_OUTPUT.PUT_LINE('Confirmed Cases: ' || p_confirmed_cases);
    DBMS_OUTPUT.PUT_LINE('Recovered Cases: ' || p_recovered_cases);
    DBMS_OUTPUT.PUT_LINE('Deaths: ' || p_deaths);
    DBMS_OUTPUT.PUT_LINE('Status: PENDING');

EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(
            -20005, 'Weekly report already exists.'
        );
END;
/

SHOW ERRORS PROCEDURE pr_weekly_report;

-- 5. Update health facility status

CREATE OR REPLACE PROCEDURE pr_update_facility_status (
    p_facility_id IN NUMBER,
    p_status IN VARCHAR2
)
IS
    v_status VARCHAR2(20);
BEGIN
    v_status := UPPER(TRIM(p_status));

    -- Validate facility status
    IF v_status IS NULL
       OR v_status NOT IN ('ACTIVE', 'INACTIVE') THEN
        RAISE_APPLICATION_ERROR(
            -20006, 'Status must be ACTIVE or INACTIVE.'
        );
    END IF;

    -- Update health facility
    UPDATE health_facilities
    SET status = v_status
    WHERE facility_id = p_facility_id;

    -- Check whether the facility exists
    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20007, 'Health facility not found.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('FACILITY STATUS UPDATED');
    DBMS_OUTPUT.PUT_LINE('--------------------------');
    DBMS_OUTPUT.PUT_LINE('Facility ID: ' || p_facility_id);
    DBMS_OUTPUT.PUT_LINE('New Status: ' || v_status);
END;
/

SHOW ERRORS PROCEDURE pr_update_facility_status;

-- 6. Register a new health facility

CREATE OR REPLACE PROCEDURE pr_register_facility (
    p_country_id IN NUMBER,
    p_district_id IN NUMBER,
    p_facility_type_id IN NUMBER,
    p_facility_name IN VARCHAR2,
    p_ownership IN VARCHAR2,
    p_latitude IN NUMBER,
    p_longitude IN NUMBER
)
IS
    v_facility_id NUMBER;
    v_count NUMBER;
BEGIN
    -- Validate facility name
    IF TRIM(p_facility_name) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20008, 'Facility name is required.'
        );
    END IF;

    -- Validate geographical coordinates
    IF p_latitude NOT BETWEEN -90 AND 90
       OR p_longitude NOT BETWEEN -180 AND 180 THEN
        RAISE_APPLICATION_ERROR(
            -20009, 'Invalid geographical coordinates.'
        );
    END IF;

    -- Validate district and country relationship
    IF p_district_id IS NOT NULL THEN
        SELECT COUNT(*)
        INTO v_count
        FROM districts
        WHERE district_id = p_district_id
          AND country_id = p_country_id;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20010, 'District does not belong to the selected country.'
            );
        END IF;
    END IF;

    -- Prevent duplicate facility registration
    SELECT COUNT(*)
    INTO v_count
    FROM health_facilities
    WHERE country_id = p_country_id
      AND (
          district_id = p_district_id
          OR (district_id IS NULL AND p_district_id IS NULL)
      )
      AND UPPER(TRIM(facility_name)) =
          UPPER(TRIM(p_facility_name));

    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20011, 'Health facility already exists.'
        );
    END IF;

    -- Register health facility
    INSERT INTO health_facilities (
        country_id,
        district_id,
        facility_type_id,
        facility_name,
        ownership,
        latitude,
        longitude,
        status
    )
    VALUES (
        p_country_id,
        p_district_id,
        p_facility_type_id,
        TRIM(p_facility_name),
        p_ownership,
        p_latitude,
        p_longitude,
        'ACTIVE'
    )
    RETURNING facility_id INTO v_facility_id;

    DBMS_OUTPUT.PUT_LINE('HEALTH FACILITY REGISTERED');
    DBMS_OUTPUT.PUT_LINE('----------------------------');
    DBMS_OUTPUT.PUT_LINE('Facility ID: ' || v_facility_id);
    DBMS_OUTPUT.PUT_LINE('Facility Name: ' || p_facility_name);
    DBMS_OUTPUT.PUT_LINE('Status: ACTIVE');
END;
/

SHOW ERRORS PROCEDURE pr_register_facility;