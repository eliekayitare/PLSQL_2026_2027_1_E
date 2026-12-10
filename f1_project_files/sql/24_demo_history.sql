SET SERVEROUTPUT ON

BEGIN
    pkg_ui.set_season_lock('fia_director', 2026, 'Y');
    pkg_ui.set_season_lock('fia_director', 2026, 'N');
    pkg_ui.show_history('fia_director', 5);
    pkg_ui.show_load_report('fia_director');
END;
/
