CREATE OR REPLACE PACKAGE pkg_interface IS
    -- Action: Distribute fertilizer (calls the secure package)
    PROCEDURE do_distribute_fertilizer(
        p_officer_id IN NUMBER, 
        p_farmer_id IN NUMBER, 
        p_input_id IN NUMBER, 
        p_quantity IN NUMBER
    );
    
    -- Report: Farmer Dashboard
    PROCEDURE show_farmer_dashboard(p_farmer_id IN NUMBER);
    
    -- Report: District Summary
    PROCEDURE show_district_summary(p_district_name IN VARCHAR2);
END pkg_interface;
/

CREATE OR REPLACE PACKAGE BODY pkg_interface IS

    -- 1. USER ACTION: Distribute Fertilizer
    PROCEDURE do_distribute_fertilizer(
        p_officer_id IN NUMBER, 
        p_farmer_id IN NUMBER, 
        p_input_id IN NUMBER, 
        p_quantity IN NUMBER
    ) IS
        v_msg VARCHAR2(1000);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- PROCESSING DISTRIBUTION ---');
        -- This calls the secure package that checks roles and triggers!
        pkg_agri_subsidy.pr_distribute_fertilizer(p_officer_id, p_farmer_id, p_input_id, p_quantity, v_msg);
        DBMS_OUTPUT.PUT_LINE('Result: ' || v_msg);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('System Error: ' || SQLERRM);
    END do_distribute_fertilizer;

    -- 2. USER ACTION: View Farmer Dashboard
    PROCEDURE show_farmer_dashboard(p_farmer_id IN NUMBER) IS
        v_name VARCHAR2(100);
        v_district VARCHAR2(50);
        v_land NUMBER;
        v_total_fert NUMBER;
    BEGIN
        SELECT f.first_name || ' ' || f.last_name, d.district_name, SUM(lp.land_size_hectares)
        INTO v_name, v_district, v_land
        FROM farmers f
        JOIN districts d ON f.district_id = d.district_id
        LEFT JOIN land_parcels lp ON f.farmer_id = lp.farmer_id
        WHERE f.farmer_id = p_farmer_id
        GROUP BY f.first_name, f.last_name, d.district_name;

        SELECT NVL(SUM(quantity_given), 0) INTO v_total_fert
        FROM distributions WHERE farmer_id = p_farmer_id;

        DBMS_OUTPUT.PUT_LINE('=======================================');
        DBMS_OUTPUT.PUT_LINE('      FARMER DASHBOARD (ID: ' || p_farmer_id || ')');
        DBMS_OUTPUT.PUT_LINE('=======================================');
        DBMS_OUTPUT.PUT_LINE('Name:      ' || v_name);
        DBMS_OUTPUT.PUT_LINE('District:  ' || v_district);
        DBMS_OUTPUT.PUT_LINE('Total Land:' || v_land || ' Hectares');
        DBMS_OUTPUT.PUT_LINE('Fertilizer Received: ' || v_total_fert || ' Kg');
        DBMS_OUTPUT.PUT_LINE('=======================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Error: Farmer ID ' || p_farmer_id || ' not found.');
    END show_farmer_dashboard;

    -- 3. USER ACTION: View District Summary
    PROCEDURE show_district_summary(p_district_name IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- DISTRICT SUMMARY: ' || UPPER(p_district_name) || ' ---');
        FOR rec IN (
            SELECT i.input_name, SUM(dp.quantity_given) as total_used
            FROM distributions dp
            JOIN farmers f ON dp.farmer_id = f.farmer_id
            JOIN districts d ON f.district_id = d.district_id
            JOIN inputs i ON dp.input_id = i.input_id
            WHERE d.district_name = p_district_name
            GROUP BY i.input_name
            ORDER BY total_used DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(rec.input_name, 25) || ' : ' || rec.total_used || ' Kg');
        END LOOP;
    END show_district_summary;

END pkg_interface;
/