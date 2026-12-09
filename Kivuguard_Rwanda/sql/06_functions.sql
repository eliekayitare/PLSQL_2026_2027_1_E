-- =====================================================
-- PROJECT: KIVUGUARD RWANDA
-- FILE: 06_functions.sql
-- PURPOSE: Reusable PL/SQL business functions
-- =====================================================

SET SERVEROUTPUT ON;

-- 1. CHECK ACTIVE USER

CREATE OR REPLACE FUNCTION fn_is_user_active(
    p_user_id NUMBER
) RETURN NUMBER IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM users
    WHERE user_id = p_user_id
      AND status = 'ACTIVE';

    RETURN CASE WHEN v_count = 1 THEN 1 ELSE 0 END;
END;
/

-- 2. GET USER ROLE

CREATE OR REPLACE FUNCTION fn_get_user_role(
    p_user_id NUMBER
) RETURN VARCHAR2 IS
    v_role roles.role_name%TYPE;
BEGIN
    SELECT r.role_name
    INTO v_role
    FROM users u
    JOIN roles r ON u.role_id = r.role_id
    WHERE u.user_id = p_user_id
      AND u.status = 'ACTIVE';

    RETURN v_role;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- 3. VALIDATE FISHING LICENSE

CREATE OR REPLACE FUNCTION fn_has_valid_license(
    p_fisherman_id NUMBER,
    p_license_id NUMBER,
    p_on_date DATE DEFAULT CURRENT_DATE
) RETURN NUMBER IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM fishing_licenses
    WHERE fisherman_id = p_fisherman_id
      AND license_id = p_license_id
      AND status = 'ACTIVE'
      AND approved_by IS NOT NULL
      AND TRUNC(p_on_date)
          BETWEEN TRUNC(issue_date)
          AND TRUNC(expiry_date);

    RETURN CASE WHEN v_count = 1 THEN 1 ELSE 0 END;
END;
/

-- 4. CHECK FISHING ZONE STATUS

CREATE OR REPLACE FUNCTION fn_is_zone_open(
    p_zone_id NUMBER
) RETURN NUMBER IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM fishing_zones
    WHERE zone_id = p_zone_id
      AND status = 'OPEN'
      AND (
          restriction_until IS NULL
          OR restriction_until <=
             CAST(CURRENT_TIMESTAMP AS TIMESTAMP)
      );

    RETURN CASE WHEN v_count = 1 THEN 1 ELSE 0 END;
END;
/

-- 5. VALIDATE BOAT REGISTRATION

CREATE OR REPLACE FUNCTION fn_is_boat_registered(
    p_boat_id NUMBER,
    p_fisherman_id NUMBER
) RETURN NUMBER IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM boats
    WHERE boat_id = p_boat_id
      AND fisherman_id = p_fisherman_id
      AND status = 'ACTIVE'
      AND TRIM(registration_number) IS NOT NULL;

    RETURN CASE WHEN v_count = 1 THEN 1 ELSE 0 END;
END;
/

-- 6. CLASSIFY WEATHER METRIC
-- Advisory classification only.

CREATE OR REPLACE FUNCTION fn_get_weather_risk(
    p_metric_name VARCHAR2,
    p_value NUMBER,
    p_unit VARCHAR2,
    p_interval_seconds NUMBER DEFAULT NULL
) RETURN VARCHAR2 IS
    v_caution NUMBER;
    v_danger NUMBER;
BEGIN
    IF p_value IS NULL OR p_value < 0 THEN
        RETURN 'UNKNOWN';
    END IF;

    SELECT caution_value, danger_value
    INTO v_caution, v_danger
    FROM risk_thresholds
    WHERE metric_name = p_metric_name
      AND unit = p_unit
      AND status = 'ACTIVE'
      AND (
          interval_seconds = p_interval_seconds
          OR (
              interval_seconds IS NULL
              AND p_interval_seconds IS NULL
          )
      );

    IF v_caution < 0 OR v_danger <= v_caution THEN
        RETURN 'UNKNOWN';
    ELSIF p_value >= v_danger THEN
        RETURN 'HIGH';
    ELSIF p_value >= v_caution THEN
        RETURN 'CAUTION';
    ELSE
        RETURN 'LOW';
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
        RETURN 'UNKNOWN';
END;
/

-- 7. COUNT CONFIRMED VIOLATIONS

CREATE OR REPLACE FUNCTION fn_count_violations(
    p_zone_id NUMBER,
    p_days NUMBER DEFAULT 7
) RETURN NUMBER IS
    v_count NUMBER;
    v_now TIMESTAMP :=
        CAST(CURRENT_TIMESTAMP AS TIMESTAMP);
BEGIN
    IF p_days IS NULL OR p_days <= 0 THEN
        RAISE_APPLICATION_ERROR(
            -20101,
            'Number of days must be positive'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM illegal_fishing_reports
    WHERE zone_id = p_zone_id
      AND status = 'CONFIRMED'
      AND incident_time BETWEEN
          v_now - NUMTODSINTERVAL(p_days, 'DAY')
          AND v_now;

    RETURN v_count;
END;
/

-- 8. CALCULATE TOTAL FISH CATCH

CREATE OR REPLACE FUNCTION fn_get_total_catch(
    p_trip_id NUMBER
) RETURN NUMBER IS
    v_total NUMBER;
BEGIN
    SELECT NVL(SUM(catch_weight_kg), 0)
    INTO v_total
    FROM catch_records
    WHERE trip_id = p_trip_id;

    RETURN v_total;
END;
/

-- 9. CALCULATE EMERGENCY RESPONSE TIME
-- Returns minutes until first recorded response.

CREATE OR REPLACE FUNCTION fn_emergency_duration(
    p_emergency_id NUMBER
) RETURN NUMBER IS
    v_duration INTERVAL DAY(9) TO SECOND;
BEGIN
    SELECT responded_at - reported_at
    INTO v_duration
    FROM emergency_reports
    WHERE emergency_id = p_emergency_id;

    RETURN ROUND(
        EXTRACT(DAY FROM v_duration) * 1440
        + EXTRACT(HOUR FROM v_duration) * 60
        + EXTRACT(MINUTE FROM v_duration)
        + EXTRACT(SECOND FROM v_duration) / 60,
        2
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- 10. GET DISTRICT NAME

CREATE OR REPLACE FUNCTION fn_get_district_name(
    p_district_id NUMBER
) RETURN VARCHAR2 IS
    v_name districts.district_name%TYPE;
BEGIN
    SELECT district_name
    INTO v_name
    FROM districts
    WHERE district_id = p_district_id;

    RETURN v_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- =====================================================
-- VERIFY FUNCTION COMPILATION
-- =====================================================

SELECT object_name, status
FROM user_objects
WHERE object_type = 'FUNCTION'
AND object_name IN (
    'FN_IS_USER_ACTIVE',
    'FN_GET_USER_ROLE',
    'FN_HAS_VALID_LICENSE',
    'FN_IS_ZONE_OPEN',
    'FN_IS_BOAT_REGISTERED',
    'FN_GET_WEATHER_RISK',
    'FN_COUNT_VIOLATIONS',
    'FN_GET_TOTAL_CATCH',
    'FN_EMERGENCY_DURATION',
    'FN_GET_DISTRICT_NAME'
)
ORDER BY object_name;

SELECT name, line, position, text
FROM user_errors
WHERE type = 'FUNCTION'
ORDER BY name, sequence;

SELECT district_id,
       fn_get_district_name(district_id) AS district
FROM districts;

SELECT
    fn_is_user_active(-1) AS active_user,
    fn_has_valid_license(-1, -1) AS valid_license,
    fn_is_zone_open(-1) AS zone_open,
    fn_is_boat_registered(-1, -1) AS valid_boat,
    fn_get_total_catch(-1) AS total_catch,
    fn_get_weather_risk(
        'wind_gusts_10m', NULL, 'km/h'
    ) AS weather_risk
FROM dual;
