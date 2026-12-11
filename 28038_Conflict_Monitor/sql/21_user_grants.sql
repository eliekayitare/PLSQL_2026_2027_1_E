-- Prerequisite: Oracle users CONFLICT_ANALYST and CONFLICT_OFFICER must already
-- exist in XEPDB1 and have CREATE SESSION. An administrator creates them
-- separately with private passwords; do not put those passwords in this file.
-- Run as CONFLICT_MONITOR after scripts 09, 13, 15, 17, 19 and 20.
DECLARE
    l_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_count FROM project_users WHERE oracle_username = 'CONFLICT_ANALYST';
    IF l_count = 0 THEN
        project_security.add_user('CONFLICT_ANALYST', 'Project analyst', 'ANALYST');
    END IF;
    SELECT COUNT(*) INTO l_count FROM project_users WHERE oracle_username = 'CONFLICT_OFFICER';
    IF l_count = 0 THEN
        project_security.add_user('CONFLICT_OFFICER', 'Project data officer', 'DATA_OFFICER');
    END IF;
END;
/
COMMIT;

GRANT EXECUTE ON project_security TO conflict_analyst;
GRANT EXECUTE ON alert_management TO conflict_analyst;
GRANT EXECUTE ON regional_alert_management TO conflict_analyst;
GRANT EXECUTE ON analyst_reports TO conflict_analyst;
GRANT EXECUTE ON data_officer_api TO conflict_officer;
GRANT EXECUTE ON load_new_staging TO conflict_officer;
GRANT INSERT ON ged_staging TO conflict_officer;
