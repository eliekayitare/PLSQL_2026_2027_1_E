-- PHDS AUTOMATIC AUDIT TRAIL
-- Business Rule 6: Audit verified weekly report changes

SET SERVEROUTPUT ON;

CREATE OR REPLACE TRIGGER trg_audit_weekly_report
AFTER UPDATE OF suspected_cases,
                confirmed_cases,
                recovered_cases,
                deaths
ON weekly_reports
FOR EACH ROW

BEGIN

    IF :OLD.status = 'VERIFIED'
       AND (
           :OLD.suspected_cases <> :NEW.suspected_cases
           OR :OLD.confirmed_cases <> :NEW.confirmed_cases
           OR :OLD.recovered_cases <> :NEW.recovered_cases
           OR :OLD.deaths <> :NEW.deaths
       )
    THEN

        INSERT INTO audit_logs (
            user_id,
            database_user,
            table_name,
            action_type,
            record_id,
            old_value,
            new_value,
            action_date
        )
        VALUES (
            pkg_user_session.get_user_id(),
            SYS_CONTEXT('USERENV', 'SESSION_USER'),
            'WEEKLY_REPORTS',
            'UPDATE',
            :OLD.report_id,

            'Suspected Cases: ' || :OLD.suspected_cases
            || ', Confirmed Cases: ' || :OLD.confirmed_cases
            || ', Recovered Cases: ' || :OLD.recovered_cases
            || ', Deaths: ' || :OLD.deaths,

            'Suspected Cases: ' || :NEW.suspected_cases
            || ', Confirmed Cases: ' || :NEW.confirmed_cases
            || ', Recovered Cases: ' || :NEW.recovered_cases
            || ', Deaths: ' || :NEW.deaths,

            SYSTIMESTAMP
        );

    END IF;

END;
/

SHOW ERRORS TRIGGER trg_audit_weekly_report;

-- ==========================================
-- ADMINISTRATIVE AUDIT HISTORY
-- ==========================================

CREATE OR REPLACE TRIGGER trg_audit_facility_status
AFTER UPDATE OF status ON health_facilities
FOR EACH ROW
BEGIN

    IF :OLD.status <> :NEW.status THEN

        INSERT INTO audit_logs (
            user_id,
            database_user,
            table_name,
            action_type,
            record_id,
            old_value,
            new_value,
            action_date
        )
        VALUES (
            pkg_user_session.get_user_id(),
            SYS_CONTEXT('USERENV', 'SESSION_USER'),
            'HEALTH_FACILITIES',
            'UPDATE',
            :OLD.facility_id,
            'Status: ' || :OLD.status,
            'Status: ' || :NEW.status,
            SYSTIMESTAMP
        );

    END IF;

END;
/

SHOW ERRORS TRIGGER trg_audit_facility_status;


CREATE OR REPLACE TRIGGER trg_audit_user_status
AFTER UPDATE OF status, role_id ON app_users
FOR EACH ROW
BEGIN

    IF :OLD.status <> :NEW.status
       OR :OLD.role_id <> :NEW.role_id THEN

        INSERT INTO audit_logs (
            user_id,
            database_user,
            table_name,
            action_type,
            record_id,
            old_value,
            new_value,
            action_date
        )
        VALUES (
            pkg_user_session.get_user_id(),
            SYS_CONTEXT('USERENV', 'SESSION_USER'),
            'APP_USERS',
            'UPDATE',
            :OLD.user_id,
            'Status: ' || :OLD.status
                || ', Role ID: ' || :OLD.role_id,
            'Status: ' || :NEW.status
                || ', Role ID: ' || :NEW.role_id,
            SYSTIMESTAMP
        );

    END IF;

END;
/

SHOW ERRORS TRIGGER trg_audit_user_status;