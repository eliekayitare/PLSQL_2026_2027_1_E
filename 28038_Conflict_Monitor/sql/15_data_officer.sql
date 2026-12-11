-- Run as CONFLICT_MONITOR after project_security and load_incidents exist.
-- Initial-load wrapper: load_incidents intentionally refuses a second load.
CREATE OR REPLACE PACKAGE data_officer_api AUTHID DEFINER AS
    PROCEDURE load_initial_staging;
    PROCEDURE show_load_counts;
END data_officer_api;
/
SHOW ERRORS PACKAGE data_officer_api;

CREATE OR REPLACE PACKAGE BODY data_officer_api AS
    PROCEDURE load_initial_staging IS
    BEGIN
        project_security.require_role('DATA_OFFICER');
        load_incidents;
    END;

    PROCEDURE show_load_counts IS
        l_staged NUMBER;
        l_loaded NUMBER;
        l_rejected NUMBER;
    BEGIN
        project_security.require_role('DATA_OFFICER');
        SELECT COUNT(*) INTO l_staged FROM ged_staging;
        SELECT COUNT(*) INTO l_loaded FROM incidents;
        SELECT COUNT(*) INTO l_rejected FROM incident_load_rejections;
        DBMS_OUTPUT.PUT_LINE('Staged: ' || l_staged || '; loaded: ' || l_loaded || '; rejected: ' || l_rejected);
    END;
END data_officer_api;
/
SHOW ERRORS PACKAGE BODY data_officer_api;
