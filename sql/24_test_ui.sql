SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    PROCEDURE t (p_label IN VARCHAR2, p_call IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) || '##### ' || p_label);
        EXECUTE IMMEDIATE 'BEGIN ' || p_call || ' END;';
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('BLOCKED: ' || SQLERRM);
    END t;
BEGIN
    t('1  Health officer sees the dashboard',          'pkg_medtrack_ui.dashboard(''officer1'');');
    t('2  Pharmacy staff see their own stock alerts',  'pkg_medtrack_ui.stock_alerts(''staff1'');');
    t('3  Patient searches for a medicine',            'pkg_medtrack_ui.find_medicine(''patient1'', ''Xanax'');');
    t('4  Health officer sees the shortage outlook',   'pkg_medtrack_ui.shortage_outlook(''officer1'');');
    t('5  Staff see shortage warnings for their stock','pkg_medtrack_ui.shortage_warnings(''staff1'');');
    t('6  Patient tries the dashboard (blocked)',      'pkg_medtrack_ui.dashboard(''patient1'');');
    t('7  Inactive staff account (blocked)',           'pkg_medtrack_ui.stock_alerts(''staff_old'');');
    t('8  Unknown user (blocked)',                     'pkg_medtrack_ui.dashboard(''nobody'');');
    t('9  Patient search that is too short (blocked)', 'pkg_medtrack_ui.find_medicine(''patient1'', ''ab'');');
END;
/