-- Run after the incremental staging tables and procedure are installed.
CREATE OR REPLACE PACKAGE data_officer_api AUTHID DEFINER AS
    PROCEDURE load_initial_staging;
    PROCEDURE show_load_counts;
    PROCEDURE show_rejections;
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
        l_initial_rejected NUMBER;
        l_incremental_rejected NUMBER;
    BEGIN
        project_security.require_role('DATA_OFFICER');
        SELECT COUNT(*) INTO l_staged FROM ged_staging;
        SELECT COUNT(*) INTO l_loaded FROM incidents;
        SELECT COUNT(*) INTO l_initial_rejected FROM incident_load_rejections;
        SELECT COUNT(*) INTO l_incremental_rejected FROM staging_load_results WHERE outcome = 'REJECTED';
        DBMS_OUTPUT.PUT_LINE('Staged: ' || l_staged || '; loaded: ' || l_loaded ||
            '; rejected: ' || (l_initial_rejected + l_incremental_rejected));
    END;

    PROCEDURE show_rejections IS
        l_count NUMBER := 0;
    BEGIN
        project_security.require_role('DATA_OFFICER');
        FOR r IN (
            SELECT staging_id, error_code, error_message FROM incident_load_rejections
            UNION ALL
            SELECT staging_id, error_code, error_message FROM staging_load_results WHERE outcome = 'REJECTED'
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('Staging ID ' || r.staging_id || ': ' || r.error_message || ' (Oracle code ' || r.error_code || ')');
            l_count := l_count + 1;
        END LOOP;
        IF l_count = 0 THEN DBMS_OUTPUT.PUT_LINE('No rejected records.'); END IF;
    END;
END data_officer_api;
/
SHOW ERRORS PACKAGE BODY data_officer_api;
