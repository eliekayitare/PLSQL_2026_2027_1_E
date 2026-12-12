CREATE OR REPLACE PACKAGE pkg_catch_management
AUTHID DEFINER AS

    PROCEDURE record_catch(
        p_trip_id NUMBER,
        p_species_id NUMBER,
        p_weight NUMBER
    );

    PROCEDURE view_my_catches;

    PROCEDURE district_catch_summary;

END pkg_catch_management;
/

CREATE OR REPLACE PACKAGE BODY pkg_catch_management AS

    PROCEDURE record_catch(
        p_trip_id NUMBER,
        p_species_id NUMBER,
        p_weight NUMBER
    ) IS
        v_fisherman_id NUMBER;
        v_trip_status VARCHAR2(20);
        v_species_count NUMBER;

    BEGIN
        pkg_security.require_role('FISHERMAN');

        SELECT fisherman_id
        INTO v_fisherman_id
        FROM fishermen
        WHERE user_id = pkg_security.get_current_user_id()
          AND status = 'ACTIVE';

        IF p_weight IS NULL OR p_weight <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20501, 'Catch weight must be positive'
            );
        END IF;

        SELECT status
        INTO v_trip_status
        FROM fishing_trips
        WHERE trip_id = p_trip_id
          AND fisherman_id = v_fisherman_id
        FOR UPDATE;

        IF v_trip_status NOT IN ('ONGOING', 'COMPLETED') THEN
            RAISE_APPLICATION_ERROR(
                -20502, 'Trip is not eligible for catch recording'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_species_count
        FROM fish_species
        WHERE species_id = p_species_id;

        IF v_species_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20503, 'Fish species not found'
            );
        END IF;

        INSERT INTO catch_records (
            trip_id,
            species_id,
            catch_weight_kg,
            catch_time
        )
        VALUES (
            p_trip_id,
            p_species_id,
            p_weight,
            LOCALTIMESTAMP
        );

        DBMS_OUTPUT.PUT_LINE(
            'Catch recorded successfully'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20504, 'Fisherman or authorized trip not found'
            );
    END record_catch;


    PROCEDURE view_my_catches IS

        CURSOR c_catches IS
            SELECT c.catch_id,
                   c.trip_id,
                   s.common_name,
                   c.catch_weight_kg,
                   c.catch_time
            FROM catch_records c
            JOIN fish_species s
                ON c.species_id = s.species_id
            JOIN fishing_trips t
                ON c.trip_id = t.trip_id
            JOIN fishermen f
                ON t.fisherman_id = f.fisherman_id
            WHERE f.user_id =
                pkg_security.get_current_user_id()
              AND f.status = 'ACTIVE'
            ORDER BY c.catch_time DESC;

    BEGIN
        pkg_security.require_role('FISHERMAN');

        FOR r IN c_catches LOOP
            DBMS_OUTPUT.PUT_LINE(
                'Catch ID: ' || r.catch_id ||
                ' | Trip: ' || r.trip_id ||
                ' | Species: ' || r.common_name ||
                ' | Weight: ' || r.catch_weight_kg || ' kg'
            );
        END LOOP;

    END view_my_catches;


    PROCEDURE district_catch_summary IS
        v_district_id NUMBER;

    BEGIN
        pkg_security.require_role('OFFICER');

        SELECT district_id
        INTO v_district_id
        FROM users
        WHERE user_id =
            pkg_security.get_current_user_id();

        pkg_security.require_district(v_district_id);

        FOR r IN (
            SELECT s.common_name,
                   COUNT(*) AS total_records,
                   SUM(c.catch_weight_kg) AS total_weight
            FROM catch_records c
            JOIN fish_species s
                ON c.species_id = s.species_id
            JOIN fishing_trips t
                ON c.trip_id = t.trip_id
            JOIN fishing_zones z
                ON t.zone_id = z.zone_id
            WHERE z.district_id = v_district_id
            GROUP BY s.common_name
        ) LOOP

            DBMS_OUTPUT.PUT_LINE(
                r.common_name ||
                ' | Records: ' || r.total_records ||
                ' | Total weight: ' || r.total_weight || ' kg'
            );

        END LOOP;

    END district_catch_summary;

END pkg_catch_management;
/

GRANT EXECUTE ON pkg_catch_management
TO KIVUGUARD_APP;



SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'PKG_CATCH_MANAGEMENT';

SELECT * FROM fish_species;

SELECT trip_id, fisherman_id, status
FROM fishing_trips;