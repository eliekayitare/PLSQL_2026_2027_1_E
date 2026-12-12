SET SERVEROUTPUT ON;

-- ==========================================
-- TEST 1: User Action (Distribute Fertilizer)
-- ==========================================
BEGIN
    DBMS_OUTPUT.PUT_LINE('>>> TESTING USER ACTION <<<');
    pkg_interface.do_distribute_fertilizer(1, 1066, 1, 2);
END;
/

-- ==========================================
-- TEST 2: Farmer Dashboard
-- ==========================================
BEGIN
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('>>> TESTING FARMER DASHBOARD <<<');
    pkg_interface.show_farmer_dashboard(1066);
END;
/

-- ==========================================
-- TEST 3: District Summary
-- ==========================================
BEGIN
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('>>> TESTING DISTRICT SUMMARY <<<');
    pkg_interface.show_district_summary('Huye');
END;
/