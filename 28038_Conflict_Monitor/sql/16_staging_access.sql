-- Run as CONFLICT_MONITOR. The owner remains the trusted database administrator.
-- Other sessions inserting into staging must be active data officers.
CREATE OR REPLACE TRIGGER staging_officer_access_trg
BEFORE INSERT ON ged_staging
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'CONFLICT_MONITOR' THEN
        project_security.require_role('DATA_OFFICER');
    END IF;
END;
/
SHOW ERRORS TRIGGER staging_officer_access_trg;

GRANT INSERT ON ged_staging TO conflict_officer;
