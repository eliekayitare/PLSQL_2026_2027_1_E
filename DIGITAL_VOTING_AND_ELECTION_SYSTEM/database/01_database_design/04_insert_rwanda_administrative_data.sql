
-- ============================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 04_insert_rwanda_administrative_data.sql
-- PURPOSE: Insert Rwanda's 5 administrative areas and 30 districts
-- AUTHOR: Umuhoza Chanisse
-- STUDENT ID: 27769
-- DATABASE: Oracle XE - VOTING_OWNER
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_province_id NUMBER;
    v_count       NUMBER;

    PROCEDURE add_province(p_name VARCHAR2) IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM PROVINCES
        WHERE UPPER(PROVINCE_NAME) = UPPER(p_name);

        IF v_count = 0 THEN
            INSERT INTO PROVINCES (PROVINCE_NAME)
            VALUES (p_name);
        END IF;
    END add_province;

    PROCEDURE add_district(
        p_district_name VARCHAR2,
        p_province_name VARCHAR2
    ) IS
        v_province_id NUMBER;
        v_count       NUMBER;
    BEGIN
        SELECT PROVINCE_ID
        INTO v_province_id
        FROM PROVINCES
        WHERE UPPER(PROVINCE_NAME) = UPPER(p_province_name);

        SELECT COUNT(*)
        INTO v_count
        FROM DISTRICTS
        WHERE UPPER(DISTRICT_NAME) = UPPER(p_district_name);

        IF v_count = 0 THEN
            INSERT INTO DISTRICTS (
                DISTRICT_NAME,
                PROVINCE_ID
            )
            VALUES (
                p_district_name,
                v_province_id
            );
        END IF;
    END add_district;

BEGIN
    -- --------------------------------------------------------
    -- PART A: INSERT THE FIVE ADMINISTRATIVE AREAS
    -- --------------------------------------------------------

    add_province('City of Kigali');
    add_province('Eastern Province');
    add_province('Northern Province');
    add_province('Southern Province');
    add_province('Western Province');

    -- --------------------------------------------------------
    -- PART B: CITY OF KIGALI - 3 DISTRICTS
    -- --------------------------------------------------------

    add_district('Gasabo', 'City of Kigali');
    add_district('Kicukiro', 'City of Kigali');
    add_district('Nyarugenge', 'City of Kigali');

    -- --------------------------------------------------------
    -- PART C: EASTERN PROVINCE - 7 DISTRICTS
    -- --------------------------------------------------------

    add_district('Bugesera', 'Eastern Province');
    add_district('Gatsibo', 'Eastern Province');
    add_district('Kayonza', 'Eastern Province');
    add_district('Kirehe', 'Eastern Province');
    add_district('Ngoma', 'Eastern Province');
    add_district('Nyagatare', 'Eastern Province');
    add_district('Rwamagana', 'Eastern Province');

    -- --------------------------------------------------------
    -- PART D: NORTHERN PROVINCE - 5 DISTRICTS
    -- --------------------------------------------------------

    add_district('Burera', 'Northern Province');
    add_district('Gakenke', 'Northern Province');
    add_district('Gicumbi', 'Northern Province');
    add_district('Musanze', 'Northern Province');
    add_district('Rulindo', 'Northern Province');

    -- --------------------------------------------------------
    -- PART E: SOUTHERN PROVINCE - 8 DISTRICTS
    -- --------------------------------------------------------

    add_district('Gisagara', 'Southern Province');
    add_district('Huye', 'Southern Province');
    add_district('Kamonyi', 'Southern Province');
    add_district('Muhanga', 'Southern Province');
    add_district('Nyamagabe', 'Southern Province');
    add_district('Nyanza', 'Southern Province');
    add_district('Nyaruguru', 'Southern Province');
    add_district('Ruhango', 'Southern Province');

    -- --------------------------------------------------------
    -- PART F: WESTERN PROVINCE - 7 DISTRICTS
    -- --------------------------------------------------------

    add_district('Karongi', 'Western Province');
    add_district('Ngororero', 'Western Province');
    add_district('Nyabihu', 'Western Province');
    add_district('Nyamasheke', 'Western Province');
    add_district('Rubavu', 'Western Province');
    add_district('Rusizi', 'Western Province');
    add_district('Rutsiro', 'Western Province');

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Rwanda administrative data inserted successfully.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Expected: 5 administrative areas and 30 districts.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
        RAISE;
END;
/

