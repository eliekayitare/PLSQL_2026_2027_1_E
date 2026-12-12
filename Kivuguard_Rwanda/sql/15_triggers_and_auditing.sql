
--Trigger 1: License Validation
CREATE OR REPLACE TRIGGER trg_license_validation
BEFORE INSERT OR UPDATE ON fishing_licenses
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    IF :NEW.expiry_date <= :NEW.issue_date THEN
        RAISE_APPLICATION_ERROR(
            -20801, 'Invalid licence dates'
        );
    END IF;

    IF :NEW.status = 'ACTIVE' THEN

        IF :NEW.expiry_date <= SYSDATE
           OR :NEW.approved_by IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20802, 'Valid officer approval required'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_count
        FROM users u
        JOIN roles r ON u.role_id = r.role_id
        WHERE u.user_id = :NEW.approved_by
          AND r.role_name = 'OFFICER'
          AND u.status = 'ACTIVE';

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20803, 'Invalid approving officer'
            );
        END IF;

    END IF;
END;
/

-- Trigger 2  Catch Validation
CREATE OR REPLACE TRIGGER trg_catch_validation
BEFORE INSERT OR UPDATE ON catch_records
FOR EACH ROW
DECLARE
    v_status VARCHAR2(20);
BEGIN
    IF :NEW.catch_weight_kg IS NULL
       OR :NEW.catch_weight_kg <= 0 THEN
        RAISE_APPLICATION_ERROR(
            -20804, 'Catch weight must be positive'
        );
    END IF;

    SELECT status
    INTO v_status
    FROM fishing_trips
    WHERE trip_id = :NEW.trip_id;

    IF v_status NOT IN ('ONGOING', 'COMPLETED') THEN
        RAISE_APPLICATION_ERROR(
            -20805, 'Invalid trip for catch recording'
        );
    END IF;
END;
/


--Trigger 3 — Penalty validation
CREATE OR REPLACE TRIGGER trg_penalty_validation
BEFORE INSERT OR UPDATE ON penalties
FOR EACH ROW
DECLARE
    v_status VARCHAR2(25);
    v_fisherman NUMBER;
BEGIN
    IF :NEW.amount_rwf < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20806, 'Invalid penalty amount'
        );
    END IF;

    IF :NEW.status <> 'CANCELLED' THEN

        SELECT status, suspect_fisherman_id
        INTO v_status, v_fisherman
        FROM illegal_fishing_reports
        WHERE report_id = :NEW.report_id;

        IF v_status NOT IN ('CONFIRMED', 'RESOLVED')
           OR v_fisherman IS NULL
           OR v_fisherman <> :NEW.fisherman_id THEN

            RAISE_APPLICATION_ERROR(
                -20807, 'Confirmed matching report required'
            );
        END IF;

    END IF;
END;
/

--Trigger 4 — Emergency status validation

CREATE OR REPLACE TRIGGER trg_emergency_validation
BEFORE INSERT OR UPDATE ON emergency_reports
FOR EACH ROW
BEGIN
    IF INSERTING AND :NEW.status <> 'PENDING' THEN
        RAISE_APPLICATION_ERROR(
            -20808, 'New emergency must be pending'
        );
    END IF;

    IF UPDATING AND :OLD.status <> :NEW.status THEN

        IF NOT (
            (:OLD.status = 'PENDING'
             AND :NEW.status IN (
                 'RESPONDING', 'ESCALATED'
             ))
            OR
            (:OLD.status = 'ESCALATED'
             AND :NEW.status = 'RESPONDING')
            OR
            (:OLD.status = 'RESPONDING'
             AND :NEW.status = 'RESOLVED')
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20809, 'Invalid emergency status transition'
            );
        END IF;

    END IF;

    IF :NEW.status IN ('RESPONDING', 'RESOLVED')
       AND (
           :NEW.responded_at IS NULL
           OR :NEW.assigned_officer IS NULL
       ) THEN
        RAISE_APPLICATION_ERROR(
            -20810, 'Officer response information required'
        );
    END IF;

    IF :NEW.status = 'RESOLVED'
       AND (
           :NEW.resolved_at IS NULL
           OR :NEW.resolved_at < :NEW.responded_at
       ) THEN
        RAISE_APPLICATION_ERROR(
            -20811, 'Invalid resolution information'
        );
    END IF;
END;
/

--a reusable audit procedure

CREATE OR REPLACE PROCEDURE pr_write_audit(
    p_table_name VARCHAR2,
    p_record_id NUMBER,
    p_action VARCHAR2,
    p_old_values CLOB,
    p_new_values CLOB
)
AUTHID DEFINER IS
BEGIN
    INSERT INTO audit_logs (
        user_id,
        database_user,
        table_name,
        record_id,
        action_type,
        old_values,
        new_values,
        action_time
    )
    VALUES (
        pkg_security.get_current_user_id(),
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        p_table_name,
        p_record_id,
        p_action,
        p_old_values,
        p_new_values,
        LOCALTIMESTAMP
    );
END;
/

-- Audit fishing trips

CREATE OR REPLACE TRIGGER trg_audit_trips
AFTER INSERT OR UPDATE OR DELETE ON fishing_trips
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pr_write_audit(
            'FISHING_TRIPS', :NEW.trip_id,
            'INSERT', NULL,
            'Status=' || :NEW.status ||
            '; Validation=' || :NEW.validation_status
        );
    ELSIF UPDATING THEN
        pr_write_audit(
            'FISHING_TRIPS', :NEW.trip_id,
            'UPDATE',
            'Status=' || :OLD.status ||
            '; Validation=' || :OLD.validation_status,
            'Status=' || :NEW.status ||
            '; Validation=' || :NEW.validation_status
        );
    ELSE
        pr_write_audit(
            'FISHING_TRIPS', :OLD.trip_id,
            'DELETE', :OLD.status, NULL
        );
    END IF;
END;
/

--Audit fishing licences

CREATE OR REPLACE TRIGGER trg_audit_licenses
AFTER INSERT OR UPDATE OR DELETE ON fishing_licenses
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pr_write_audit(
            'FISHING_LICENSES', :NEW.license_id,
            'INSERT', NULL, :NEW.status
        );
    ELSIF UPDATING THEN
        pr_write_audit(
            'FISHING_LICENSES', :NEW.license_id,
            'UPDATE', :OLD.status, :NEW.status
        );
    ELSE
        pr_write_audit(
            'FISHING_LICENSES', :OLD.license_id,
            'DELETE', :OLD.status, NULL
        );
    END IF;
END;
/

--Audit illegal fishing reports

CREATE OR REPLACE TRIGGER trg_audit_reports
AFTER INSERT OR UPDATE OR DELETE
ON illegal_fishing_reports
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pr_write_audit(
            'ILLEGAL_FISHING_REPORTS', :NEW.report_id,
            'INSERT', NULL, :NEW.status
        );
    ELSIF UPDATING THEN
        pr_write_audit(
            'ILLEGAL_FISHING_REPORTS', :NEW.report_id,
            'UPDATE', :OLD.status, :NEW.status
        );
    ELSE
        pr_write_audit(
            'ILLEGAL_FISHING_REPORTS', :OLD.report_id,
            'DELETE', :OLD.status, NULL
        );
    END IF;
END;
/

--Audit penalties
CREATE OR REPLACE TRIGGER trg_audit_penalties
AFTER INSERT OR UPDATE OR DELETE ON penalties
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pr_write_audit(
            'PENALTIES', :NEW.penalty_id,
            'INSERT', NULL,
            :NEW.status || '; Amount=' || :NEW.amount_rwf
        );
    ELSIF UPDATING THEN
        pr_write_audit(
            'PENALTIES', :NEW.penalty_id,
            'UPDATE',
            :OLD.status || '; Amount=' || :OLD.amount_rwf,
            :NEW.status || '; Amount=' || :NEW.amount_rwf
        );
    ELSE
        pr_write_audit(
            'PENALTIES', :OLD.penalty_id,
            'DELETE', :OLD.status, NULL
        );
    END IF;
END;
/

--Audit emergencies

CREATE OR REPLACE TRIGGER trg_audit_emergencies
AFTER INSERT OR UPDATE OR DELETE ON emergency_reports
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pr_write_audit(
            'EMERGENCY_REPORTS', :NEW.emergency_id,
            'INSERT', NULL, :NEW.status
        );
    ELSIF UPDATING THEN
        pr_write_audit(
            'EMERGENCY_REPORTS', :NEW.emergency_id,
            'UPDATE', :OLD.status, :NEW.status
        );
    ELSE
        pr_write_audit(
            'EMERGENCY_REPORTS', :OLD.emergency_id,
            'DELETE', :OLD.status, NULL
        );
    END IF;
END;
/

--Automatic licence expiry

CREATE OR REPLACE PROCEDURE pr_expire_licenses
AUTHID DEFINER IS
BEGIN
    UPDATE fishing_licenses
    SET status = 'EXPIRED'
    WHERE status = 'ACTIVE'
      AND expiry_date <= SYSDATE;

    DBMS_OUTPUT.PUT_LINE(
        'Licences expired: ' || SQL%ROWCOUNT
    );
END;
/

-- Create scheduled jobs

BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name => 'JOB_EMERGENCY_ESCALATION',
        job_type => 'PLSQL_BLOCK',
        job_action =>
            'BEGIN pr_escalate_emergencies; COMMIT; END;',
        start_date => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=5',
        enabled => FALSE,
        auto_drop => FALSE
    );

    DBMS_SCHEDULER.CREATE_JOB(
        job_name => 'JOB_LICENSE_EXPIRY',
        job_type => 'PLSQL_BLOCK',
        job_action =>
            'BEGIN pr_expire_licenses; COMMIT; END;',
        start_date => SYSTIMESTAMP,
        repeat_interval => 'FREQ=HOURLY;INTERVAL=1',
        enabled => FALSE,
        auto_drop => FALSE
    );
END;
/
