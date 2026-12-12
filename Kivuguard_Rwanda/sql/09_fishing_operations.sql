
SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE pkg_fishing_operations
AUTHID DEFINER AS

    PROCEDURE register_fisherman(
        p_cooperative_id NUMBER DEFAULT NULL
    );

    PROCEDURE register_boat(
        p_registration_number VARCHAR2,
        p_boat_name VARCHAR2,
        p_boat_type VARCHAR2,
        p_capacity NUMBER
    );

    PROCEDURE apply_license(
        p_license_number VARCHAR2,
        p_issue_date DATE,
        p_expiry_date DATE
    );

    PROCEDURE approve_license(
        p_license_id NUMBER
    );

END pkg_fishing_operations;
/

CREATE OR REPLACE PACKAGE BODY pkg_fishing_operations AS

    -- Identify the authenticated fisherman
    FUNCTION current_fisherman RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        pkg_security.require_role('FISHERMAN');

        SELECT fisherman_id
        INTO v_id
        FROM fishermen
        WHERE user_id = pkg_security.get_current_user_id()
        AND status = 'ACTIVE';

        RETURN v_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20301,
                'Active fisherman registration required'
            );
    END current_fisherman;


    -- Register fisherman profile
    PROCEDURE register_fisherman(
        p_cooperative_id NUMBER DEFAULT NULL
    ) IS
        v_user_id NUMBER;
        v_district NUMBER;
        v_count NUMBER;
    BEGIN
        pkg_security.require_role('FISHERMAN');

        v_user_id := pkg_security.get_current_user_id();

        SELECT district_id
        INTO v_district
        FROM users
        WHERE user_id = v_user_id
        FOR UPDATE;

        SELECT COUNT(*)
        INTO v_count
        FROM fishermen
        WHERE user_id = v_user_id;

        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20302,
                'Fisherman already registered'
            );
        END IF;

        IF p_cooperative_id IS NOT NULL THEN

            SELECT COUNT(*)
            INTO v_count
            FROM cooperatives
            WHERE cooperative_id = p_cooperative_id
            AND district_id = v_district
            AND status = 'ACTIVE';

            IF v_count = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20303,
                    'Invalid or inactive cooperative'
                );
            END IF;

        END IF;

        INSERT INTO fishermen(
            user_id,
            cooperative_id,
            registration_date,
            status
        )
        VALUES(
            v_user_id,
            p_cooperative_id,
            SYSDATE,
            'ACTIVE'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Fisherman registered successfully'
        );

    END register_fisherman;


    -- Register a fishing boat
    PROCEDURE register_boat(
        p_registration_number VARCHAR2,
        p_boat_name VARCHAR2,
        p_boat_type VARCHAR2,
        p_capacity NUMBER
    ) IS
        v_fisherman NUMBER;
    BEGIN
        v_fisherman := current_fisherman();

        IF TRIM(p_registration_number) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20304,
                'Registration number is required'
            );
        END IF;

        IF p_capacity IS NULL OR p_capacity <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20305,
                'Boat capacity must be positive'
            );
        END IF;

        INSERT INTO boats(
            fisherman_id,
            registration_number,
            boat_name,
            boat_type,
            capacity,
            status
        )
        VALUES(
            v_fisherman,
            UPPER(TRIM(p_registration_number)),
            p_boat_name,
            p_boat_type,
            p_capacity,
            'ACTIVE'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Boat registered successfully'
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20306,
                'Boat registration already exists'
            );

    END register_boat;


    -- Submit a licence application
    PROCEDURE apply_license(
        p_license_number VARCHAR2,
        p_issue_date DATE,
        p_expiry_date DATE
    ) IS
        v_fisherman NUMBER;
    BEGIN
        v_fisherman := current_fisherman();

        IF p_issue_date IS NULL
           OR p_expiry_date IS NULL
           OR p_expiry_date <= p_issue_date
           OR p_expiry_date <= SYSDATE THEN

            RAISE_APPLICATION_ERROR(
                -20307,
                'Invalid licence dates'
            );

        END IF;

        INSERT INTO fishing_licenses(
            fisherman_id,
            license_number,
            issue_date,
            expiry_date,
            status
        )
        VALUES(
            v_fisherman,
            UPPER(TRIM(p_license_number)),
            p_issue_date,
            p_expiry_date,
            'PENDING'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Licence application submitted'
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20308,
                'Licence number already exists'
            );

    END apply_license;


    -- Approve a pending licence
    PROCEDURE approve_license(
        p_license_id NUMBER
    ) IS
        v_district NUMBER;
        v_status VARCHAR2(20);
        v_fisherman_status VARCHAR2(15);
        v_user_status VARCHAR2(15);
        v_expiry DATE;
    BEGIN
        pkg_security.require_role('OFFICER');

        SELECT u.district_id,
               l.status,
               l.expiry_date,
               f.status,
               u.status
        INTO v_district,
             v_status,
             v_expiry,
             v_fisherman_status,
             v_user_status
        FROM fishing_licenses l
        JOIN fishermen f
            ON l.fisherman_id = f.fisherman_id
        JOIN users u
            ON f.user_id = u.user_id
        WHERE l.license_id = p_license_id;

        pkg_security.require_district(v_district);

        IF v_status <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                -20309,
                'Only pending licences can be approved'
            );
        END IF;

        IF v_expiry <= SYSDATE
           OR v_fisherman_status <> 'ACTIVE'
           OR v_user_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20310,
                'Licence or fisherman is not eligible'
            );
        END IF;

        UPDATE fishing_licenses
        SET status = 'ACTIVE',
            approved_by = pkg_security.get_current_user_id()
        WHERE license_id = p_license_id
        AND status = 'PENDING'
        AND expiry_date > SYSDATE;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20309,
                'Licence is no longer eligible'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Licence approved successfully'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20311,
                'Licence not found'
            );

    END approve_license;

END pkg_fishing_operations;
/

SHOW ERRORS PACKAGE pkg_fishing_operations;
SHOW ERRORS PACKAGE BODY pkg_fishing_operations;


SELECT c.table_name,
       c.constraint_type,
       cc.column_name
FROM user_constraints c
JOIN user_cons_columns cc
ON c.constraint_name = cc.constraint_name
WHERE c.constraint_type IN ('U', 'P')
AND c.table_name IN (
    'BOATS',
    'FISHERMEN',
    'FISHING_LICENSES'
)
ORDER BY c.table_name, c.constraint_name;


GRANT EXECUTE ON pkg_fishing_operations
TO KIVUGUARD_APP;


SELECT f.fisherman_id,
       u.username,
       u.full_name,
       f.registration_date,
       f.status
FROM fishermen f
JOIN users u ON f.user_id = u.user_id;



SELECT boat_id,
       fisherman_id,
       registration_number,
       boat_name,
       boat_type,
       capacity,
       status
FROM boats;

SELECT license_id,
       fisherman_id,
       license_number,
       issue_date,
       expiry_date,
       approved_by,
       status
FROM fishing_licenses;



SELECT license_id,
       license_number,
       fisherman_id,
       approved_by,
       status
FROM fishing_licenses;

SELECT z.zone_id,
       z.zone_name,
       d.district_name,
       z.status
FROM fishing_zones z
JOIN districts d
    ON z.district_id = d.district_id
ORDER BY z.zone_id;


SELECT threshold_id,
       metric_name,
       caution_value,
       danger_value,
       unit,
       status
FROM risk_thresholds;


SELECT argument_name,
       position,
       data_type,
       in_out
FROM user_arguments
WHERE object_name = 'FN_GET_WEATHER_RISK'
ORDER BY position;


SELECT z.zone_id,
       z.zone_name,
       d.district_name,
       z.status
FROM fishing_zones z
JOIN districts d
ON z.district_id = d.district_id
ORDER BY z.zone_id;

SELECT line, text
FROM user_source
WHERE name = 'FN_GET_WEATHER_RISK'
AND type = 'FUNCTION'
ORDER BY line;