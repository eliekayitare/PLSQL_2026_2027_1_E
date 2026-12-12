CREATE OR REPLACE PACKAGE pkg_trip_management
AUTHID DEFINER AS

    PROCEDURE request_trip(
        p_boat_id NUMBER,
        p_license_id NUMBER,
        p_zone_id NUMBER,
        p_departure_time TIMESTAMP,
        p_expected_return TIMESTAMP
    );

    PROCEDURE approve_trip(
        p_trip_id NUMBER
    );

    PROCEDURE reject_trip(
        p_trip_id NUMBER
    );

    PROCEDURE start_trip(
        p_trip_id NUMBER
    );

    PROCEDURE complete_trip(
        p_trip_id NUMBER
    );

    PROCEDURE cancel_trip(
        p_trip_id NUMBER
    );

END pkg_trip_management;
/






CREATE OR REPLACE PACKAGE BODY pkg_trip_management AS

    -- Identify the authenticated fisherman
    FUNCTION current_fisherman RETURN NUMBER IS
        v_fisherman_id NUMBER;
    BEGIN
        pkg_security.require_role('FISHERMAN');

        SELECT fisherman_id
        INTO v_fisherman_id
        FROM fishermen
        WHERE user_id = pkg_security.get_current_user_id()
          AND status = 'ACTIVE';

        RETURN v_fisherman_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20401, 'Active fisherman profile required'
            );
    END current_fisherman;


    -- Submit fishing trip request
    PROCEDURE request_trip(
        p_boat_id NUMBER,
        p_license_id NUMBER,
        p_zone_id NUMBER,
        p_departure_time TIMESTAMP,
        p_expected_return TIMESTAMP
    ) IS
        v_fisherman_id NUMBER;
        v_district_id NUMBER;
        v_trip_id NUMBER;
    BEGIN
        v_fisherman_id := current_fisherman();

        IF p_departure_time IS NULL
           OR p_expected_return IS NULL
           OR p_departure_time <= LOCALTIMESTAMP
           OR p_expected_return <= p_departure_time THEN

            RAISE_APPLICATION_ERROR(
                -20402, 'Invalid trip dates'
            );
        END IF;

        IF NVL(fn_is_boat_registered(
            p_boat_id, v_fisherman_id
        ), 0) <> 1 THEN
            RAISE_APPLICATION_ERROR(
                -20403, 'Invalid or inactive boat'
            );
        END IF;

        IF NVL(fn_has_valid_license(
            v_fisherman_id,
            p_license_id,
            CAST(p_departure_time AS DATE)
        ), 0) <> 1
        OR NVL(fn_has_valid_license(
            v_fisherman_id,
            p_license_id,
            CAST(p_expected_return AS DATE)
        ), 0) <> 1 THEN
            RAISE_APPLICATION_ERROR(
                -20404, 'Valid fishing licence required'
            );
        END IF;

        SELECT district_id
        INTO v_district_id
        FROM fishing_zones
        WHERE zone_id = p_zone_id;

        pkg_security.require_district(v_district_id);

INSERT INTO fishing_trips (
    fisherman_id,
    boat_id,
    license_id,
    zone_id,
    departure_time,
    expected_return,
    status
)
VALUES (
    v_fisherman_id,
    p_boat_id,
    p_license_id,
    p_zone_id,
    p_departure_time,
    p_expected_return,
    'PENDING'
)
RETURNING trip_id INTO v_trip_id;

-- Automatically validate the new trip
pr_validate_trip(v_trip_id);
DBMS_OUTPUT.PUT_LINE(
    'Trip ID: ' || v_trip_id
);

        DBMS_OUTPUT.PUT_LINE(
            'Fishing trip request submitted successfully'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20405, 'Fishing zone not found'
            );
    END request_trip;


    -- Review approval request
    PROCEDURE approve_trip(
        p_trip_id NUMBER
    ) IS
        v_district_id NUMBER;
        v_status VARCHAR2(20);
        v_zone_status VARCHAR2(20);
    BEGIN
        pkg_security.require_role('OFFICER');

        SELECT z.district_id, t.status, z.status
        INTO v_district_id, v_status, v_zone_status
        FROM fishing_trips t
        JOIN fishing_zones z
          ON t.zone_id = z.zone_id
        WHERE t.trip_id = p_trip_id;

        pkg_security.require_district(v_district_id);

        IF v_status <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                -20406, 'Only pending trips can be reviewed'
            );
        END IF;

        IF v_zone_status <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(
                -20407, 'Fishing zone is not approved'
            );
        END IF;

        -- Fail closed until verified safety integration
        RAISE_APPLICATION_ERROR(
            -20408, 'Verified safety information unavailable'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20409, 'Fishing trip not found'
            );
    END approve_trip;


    -- Reject fishing trip
    PROCEDURE reject_trip(
        p_trip_id NUMBER
    ) IS
        v_district_id NUMBER;
    BEGIN
        pkg_security.require_role('OFFICER');

        SELECT z.district_id
        INTO v_district_id
        FROM fishing_trips t
        JOIN fishing_zones z
          ON t.zone_id = z.zone_id
        WHERE t.trip_id = p_trip_id;

        pkg_security.require_district(v_district_id);

        UPDATE fishing_trips
        SET status = 'REJECTED'
        WHERE trip_id = p_trip_id
          AND status = 'PENDING';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20410, 'Trip cannot be rejected'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Fishing trip rejected successfully'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20409, 'Fishing trip not found'
            );
    END reject_trip;


    -- Departure recording disabled pending safety integration
    PROCEDURE start_trip(
        p_trip_id NUMBER
    ) IS
        v_fisherman_id NUMBER;
    BEGIN
        v_fisherman_id := current_fisherman();

        RAISE_APPLICATION_ERROR(
            -20408, 'Trip departure authorization unavailable'
        );
    END start_trip;


    -- Record completion of an existing ongoing trip
    PROCEDURE complete_trip(
        p_trip_id NUMBER
    ) IS
        v_fisherman_id NUMBER;
    BEGIN
        v_fisherman_id := current_fisherman();

        UPDATE fishing_trips
        SET status = 'COMPLETED',
            actual_return = LOCALTIMESTAMP
        WHERE trip_id = p_trip_id
          AND fisherman_id = v_fisherman_id
          AND status = 'ONGOING'
          AND departure_time <= LOCALTIMESTAMP;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20412, 'Trip cannot be completed'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Fishing trip completed successfully'
        );
    END complete_trip;


    -- Cancel fishing trip
    PROCEDURE cancel_trip(
        p_trip_id NUMBER
    ) IS
        v_fisherman_id NUMBER;
    BEGIN
        v_fisherman_id := current_fisherman();

        UPDATE fishing_trips
        SET status = 'CANCELLED'
        WHERE trip_id = p_trip_id
          AND fisherman_id = v_fisherman_id
          AND status IN ('PENDING', 'APPROVED');

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20413, 'Trip cannot be cancelled'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Fishing trip cancelled successfully'
        );
    END cancel_trip;

END pkg_trip_management;
/
