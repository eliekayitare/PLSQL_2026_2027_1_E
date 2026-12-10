-- Run each block separately in the indicated worksheet.
SET SERVEROUTPUT ON

-- Manager: verified report access and analyst-only action blocked.
BEGIN
    social_28036.report_pkg.show_forecasts;
END;
/

DECLARE
    e_wrong_role EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_wrong_role, -20011);
BEGIN
    SAVEPOINT role_demo;
    social_28036.report_pkg.generate_forecast;
    ROLLBACK TO role_demo;
    RAISE_APPLICATION_ERROR(-20050, 'Manager unexpectedly generated a forecast.');
EXCEPTION
    WHEN e_wrong_role THEN
        ROLLBACK TO role_demo;
        DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
END;
/

-- Owner: deactivate the demo manager, then commit so their session sees it.
BEGIN
    admin_pkg.set_user_access('SOCIAL_MANAGER_28036', 'MANAGER', 'N');
    COMMIT;
END;
/

-- Manager: the Oracle login still connects, but the package blocks the action.
DECLARE
    e_inactive EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_inactive, -20010);
BEGIN
    social_28036.report_pkg.show_forecasts;
    RAISE_APPLICATION_ERROR(-20050, 'Inactive manager unexpectedly read a report.');
EXCEPTION
    WHEN e_inactive THEN
        DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
END;
/

-- Owner: restore demo access.
BEGIN
    admin_pkg.set_user_access('SOCIAL_MANAGER_28036', 'MANAGER', 'Y');
    COMMIT;
END;
/
