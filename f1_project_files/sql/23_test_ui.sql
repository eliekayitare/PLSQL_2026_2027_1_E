SET SERVEROUTPUT ON

BEGIN
    pkg_ui.show_menu;
END;
/

BEGIN
    pkg_ui.show_circuit_risk('insp_anna', 5);
END;
/

BEGIN
    pkg_ui.show_constructor_reliability('team_ferrari');
    pkg_ui.show_constructor_reliability('fia_director', 5);
END;
/

BEGIN
    pkg_ui.approve_circuit('insp_anna', 1);
    pkg_ui.suspend_circuit('fia_director', 1, NULL);
    pkg_ui.show_history('team_ferrari');
    pkg_ui.inspect_circuit('insp_anna', 1, 'LOW', 'UI test inspection');
END;
/

BEGIN
    pkg_ui.show_history('fia_director', 5);
    pkg_ui.show_load_report('fia_director');
END;
/

DELETE FROM incident_reports WHERE description = 'UI test inspection';
COMMIT;
