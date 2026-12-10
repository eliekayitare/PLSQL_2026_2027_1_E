SET SERVEROUTPUT ON
BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 1: FIA director sees every team');
    pkg_warnings.show_risk_warnings('fia_director', 2023);
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 2: a track inspector is not allowed');
    pkg_warnings.show_risk_warnings('insp_anna', 2023);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 3: a team officer sees only their own team');
    INSERT INTO app_users (username, full_name, role_id, constructor_id)
    VALUES ('team_alphatauri', 'AlphaTauri Safety Officer', 2,
            (SELECT constructor_id FROM constructors WHERE name = 'AlphaTauri'));
    pkg_warnings.show_risk_warnings('team_alphatauri', 2023);
    ROLLBACK;
    DBMS_SESSION.CLEAR_IDENTIFIER;
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('TEST 4: Ferrari officer');
    pkg_warnings.show_risk_warnings('team_ferrari', 2023);
    DBMS_SESSION.CLEAR_IDENTIFIER;
END;
/
