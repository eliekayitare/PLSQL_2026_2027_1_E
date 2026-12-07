-- ===========================================
-- PACKAGE : pkg_errors
-- Phase   : 4 - error codes of every BikeFlow rule
-- Rules   : R1 to R6, security S1 to S3
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE pkg_errors AS
    -- security
    c_err_user_not_found     CONSTANT PLS_INTEGER := -20201;   -- S1
    c_err_user_inactive      CONSTANT PLS_INTEGER := -20202;   -- S2 and R1
    c_err_not_allowed        CONSTANT PLS_INTEGER := -20203;   -- S3 and R6
    -- business rules
    c_err_bike_broken        CONSTANT PLS_INTEGER := -20204;   -- R2
    c_err_active_rental      CONSTANT PLS_INTEGER := -20205;   -- R3
    c_err_station_empty      CONSTANT PLS_INTEGER := -20206;   -- R4
    c_err_station_full       CONSTANT PLS_INTEGER := -20207;   -- R4
    c_err_bad_ride_time      CONSTANT PLS_INTEGER := -20208;   -- R5
    -- general
    c_err_not_found          CONSTANT PLS_INTEGER := -20209;
    c_err_invalid_value      CONSTANT PLS_INTEGER := -20210;
    c_err_bike_not_available CONSTANT PLS_INTEGER := -20211;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
END pkg_errors;
/

CREATE OR REPLACE PACKAGE BODY pkg_errors AS
    -- private: standard text of each error code
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_user_not_found     THEN 'User not found'
                   WHEN c_err_user_inactive      THEN 'Account is inactive'
                   WHEN c_err_not_allowed        THEN 'Action not allowed for this role'
                   WHEN c_err_bike_broken        THEN 'Bike is broken and cannot be rented'
                   WHEN c_err_active_rental      THEN 'Rider already has an active rental'
                   WHEN c_err_station_empty      THEN 'Station has no bike to rent'
                   WHEN c_err_station_full       THEN 'Station is full'
                   WHEN c_err_bad_ride_time      THEN 'Ride must end after it starts'
                   WHEN c_err_not_found          THEN 'Record not found'
                   WHEN c_err_invalid_value      THEN 'Invalid value'
                   WHEN c_err_bike_not_available THEN 'Bike is not available'
                   ELSE 'Unknown error'
               END;
    END error_text;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(p_code,
            error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
    END raise_error;
END pkg_errors;
/

-- Package test
BEGIN
    BEGIN
        pkg_errors.raise_error(pkg_errors.c_err_bike_broken, 'bike BK00001 is BROKEN');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | SQLERRM = ' || SQLERRM);
            IF SQLCODE = pkg_errors.c_err_bike_broken THEN
                DBMS_OUTPUT.PUT_LINE('Test 1: SQLCODE equals c_err_bike_broken - PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 1: FAIL');
            END IF;
    END;

    BEGIN
        pkg_errors.raise_error(pkg_errors.c_err_user_inactive, 'user rider_old');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | SQLERRM = ' || SQLERRM);
            IF SQLCODE = pkg_errors.c_err_user_inactive THEN
                DBMS_OUTPUT.PUT_LINE('Test 2: SQLCODE equals c_err_user_inactive - PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 2: FAIL');
            END IF;
    END;
END;
/