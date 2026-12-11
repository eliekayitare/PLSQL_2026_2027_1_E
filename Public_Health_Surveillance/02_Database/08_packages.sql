-- PHDS PL/SQL PACKAGES

SET SERVEROUTPUT ON;

-- 1. SURVEILLANCE PACKAGE SPECIFICATION

CREATE OR REPLACE PACKAGE pkg_surveillance AS

    PROCEDURE country_summary (
        p_country_code IN VARCHAR2
    );

    PROCEDURE disease_summary (
        p_country_code IN VARCHAR2,
        p_disease_name IN VARCHAR2,
        p_batch_id IN NUMBER
    );

    FUNCTION total_cases (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION total_deaths (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION mortality_rate (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION disease_trend (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    ) RETURN VARCHAR2;

END pkg_surveillance;
/

SHOW ERRORS PACKAGE pkg_surveillance;


-- SURVEILLANCE PACKAGE BODY

CREATE OR REPLACE PACKAGE BODY pkg_surveillance AS

    PROCEDURE country_summary (
        p_country_code IN VARCHAR2
    )
    IS
    BEGIN
        pr_country_summary(p_country_code);
    END country_summary;


    PROCEDURE disease_summary (
        p_country_code IN VARCHAR2,
        p_disease_name IN VARCHAR2,
        p_batch_id IN NUMBER
    )
    IS
    BEGIN
        pr_disease_summary(
            p_country_code,
            p_disease_name,
            p_batch_id
        );
    END disease_summary;


    FUNCTION total_cases (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    )
    RETURN NUMBER
    IS
    BEGIN
        RETURN fn_total_cases(
            p_country_id,
            p_disease_id,
            p_batch_id
        );
    END total_cases;


    FUNCTION total_deaths (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    )
    RETURN NUMBER
    IS
    BEGIN
        RETURN fn_total_deaths(
            p_country_id,
            p_disease_id,
            p_batch_id
        );
    END total_deaths;


    FUNCTION mortality_rate (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    )
    RETURN NUMBER
    IS
    BEGIN
        RETURN fn_mortality_rate(
            p_country_id,
            p_disease_id,
            p_batch_id
        );
    END mortality_rate;


    FUNCTION disease_trend (
        p_country_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_batch_id IN NUMBER
    )
    RETURN VARCHAR2
    IS
    BEGIN
        RETURN fn_disease_trend(
            p_country_id,
            p_disease_id,
            p_batch_id
        );
    END disease_trend;

END pkg_surveillance;
/

SHOW ERRORS PACKAGE BODY pkg_surveillance;

-- 2. REPORTING PACKAGE SPECIFICATION

CREATE OR REPLACE PACKAGE pkg_reporting AS

PROCEDURE submit_weekly_report (
        p_facility_id IN NUMBER,
        p_disease_id IN NUMBER,
        p_submitted_by IN NUMBER,
        p_week_start IN DATE,
        p_suspected_cases IN NUMBER,
        p_confirmed_cases IN NUMBER,
        p_deaths IN NUMBER,
        p_recovered_cases IN NUMBER DEFAULT 0
    );

    PROCEDURE generate_alerts (
        p_batch_id IN NUMBER
    );

END pkg_reporting;
/

SHOW ERRORS PACKAGE pkg_reporting;
   


-- REPORTING PACKAGE BODY

CREATE OR REPLACE PACKAGE BODY pkg_reporting AS

    PROCEDURE submit_weekly_report (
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
    BEGIN
        pr_weekly_report (
            p_facility_id,
            p_disease_id,
            p_submitted_by,
            p_week_start,
            p_suspected_cases,
            p_confirmed_cases,
            p_deaths,
            p_recovered_cases
        );
    END submit_weekly_report;


    PROCEDURE generate_alerts (
        p_batch_id IN NUMBER
    )
    IS
    BEGIN
        pr_generate_alerts(p_batch_id);
    END generate_alerts;

END pkg_reporting;
/

SHOW ERRORS PACKAGE BODY pkg_reporting;

-- 3. ADMINISTRATION PACKAGE SPECIFICATION

CREATE OR REPLACE PACKAGE pkg_administration AS

    PROCEDURE update_facility_status (
        p_facility_id IN NUMBER,
        p_status IN VARCHAR2
    );

    PROCEDURE register_facility (
        p_country_id IN NUMBER,
        p_district_id IN NUMBER,
        p_facility_type_id IN NUMBER,
        p_facility_name IN VARCHAR2,
        p_ownership IN VARCHAR2,
        p_latitude IN NUMBER,
        p_longitude IN NUMBER
    );

    FUNCTION facility_count (
        p_country_id IN NUMBER
    ) RETURN NUMBER;

END pkg_administration;
/

SHOW ERRORS PACKAGE pkg_administration;


-- ADMINISTRATION PACKAGE BODY

CREATE OR REPLACE PACKAGE BODY pkg_administration AS

    PROCEDURE update_facility_status (
        p_facility_id IN NUMBER,
        p_status IN VARCHAR2
    )
    IS
    BEGIN
        pr_update_facility_status(
            p_facility_id,
            p_status
        );
    END update_facility_status;


    PROCEDURE register_facility (
        p_country_id IN NUMBER,
        p_district_id IN NUMBER,
        p_facility_type_id IN NUMBER,
        p_facility_name IN VARCHAR2,
        p_ownership IN VARCHAR2,
        p_latitude IN NUMBER,
        p_longitude IN NUMBER
    )
    IS
    BEGIN
        pr_register_facility(
            p_country_id,
            p_district_id,
            p_facility_type_id,
            p_facility_name,
            p_ownership,
            p_latitude,
            p_longitude
        );
    END register_facility;


    FUNCTION facility_count (
        p_country_id IN NUMBER
    )
    RETURN NUMBER
    IS
    BEGIN
        RETURN fn_facility_count(p_country_id);
    END facility_count;

END pkg_administration;
/

SHOW ERRORS PACKAGE BODY pkg_administration;

-- ==========================================
-- 4. CENTRALIZED SECURITY PACKAGE
-- ==========================================

CREATE OR REPLACE PACKAGE pkg_security AS

    FUNCTION current_role RETURN VARCHAR2;

    PROCEDURE require_active_user;

    PROCEDURE require_role(
        p_role IN VARCHAR2
    );

END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

    FUNCTION current_role
    RETURN VARCHAR2
    IS
        v_user_id NUMBER;
        v_status app_users.status%TYPE;
        v_role user_roles.role_name%TYPE;

    BEGIN

        v_user_id := pkg_user_session.get_user_id();

        IF v_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20100,
                'Authentication required.'
            );
        END IF;

        SELECT u.status, r.role_name
        INTO v_status, v_role
        FROM app_users u
        JOIN user_roles r
            ON u.role_id = r.role_id
        WHERE u.user_id = v_user_id;

        IF v_status IS NULL
           OR v_status <> 'ACTIVE' THEN

            RAISE_APPLICATION_ERROR(
                -20101,
                'Inactive or locked account.'
            );

        END IF;

        RETURN v_role;

    EXCEPTION

        WHEN NO_DATA_FOUND THEN

            RAISE_APPLICATION_ERROR(
                -20102,
                'Invalid application user.'
            );

    END current_role;


    PROCEDURE require_active_user
    IS
        v_role VARCHAR2(100);

    BEGIN

        v_role := current_role();

    END require_active_user;


    PROCEDURE require_role(
        p_role IN VARCHAR2
    )
    IS
        v_role VARCHAR2(100);

    BEGIN

        v_role := current_role();

        IF p_role IS NULL
           OR v_role <> UPPER(TRIM(p_role)) THEN

            RAISE_APPLICATION_ERROR(
                -20103,
                'Access denied. Required role: '
                || p_role
            );

        END IF;

    END require_role;

END pkg_security;
/

SHOW ERRORS PACKAGE pkg_security;
SHOW ERRORS PACKAGE BODY pkg_security;