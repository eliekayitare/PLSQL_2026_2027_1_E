SELECT trigger_name, table_name, status
FROM user_triggers;

DESC tourism_observations;

DESC tourism_history;

DESC tourism_alerts;

CREATE OR REPLACE TRIGGER trg_validate_observation
BEFORE INSERT OR UPDATE ON tourism_observations
FOR EACH ROW
BEGIN
    IF :NEW.observation_value IS NULL
       OR :NEW.observation_value < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001, 'Invalid observation value.'
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_validate_observation;

UPDATE tourism_observations
SET observation_value = -500
WHERE observation_id = (
    SELECT MIN(observation_id)
    FROM tourism_observations
);


CREATE OR REPLACE TRIGGER trg_update_timestamp
BEFORE UPDATE ON tourism_observations
FOR EACH ROW
BEGIN
    :NEW.updated_at := SYSTIMESTAMP;
END;
/

SHOW ERRORS TRIGGER trg_update_timestamp;


SAVEPOINT timestamp_test;

UPDATE tourism_observations
SET observation_value = observation_value
WHERE observation_id = 1;

SELECT observation_id, updated_at
FROM tourism_observations
WHERE observation_id = 1;

ROLLBACK TO timestamp_test;

SELECT column_name, identity_column, data_default
FROM user_tab_cols
WHERE table_name = 'TOURISM_HISTORY'
AND column_name = 'HISTORY_ID';

CREATE OR REPLACE TRIGGER trg_observation_history
AFTER UPDATE OF observation_value
ON tourism_observations
FOR EACH ROW
BEGIN
    IF :OLD.observation_value <> :NEW.observation_value THEN
        INSERT INTO tourism_history (
            observation_id, country_id, indicator_id,
            report_year, old_value, new_value,
            action_type, changed_by, changed_at
        )
        VALUES (
            :OLD.observation_id, :OLD.country_id,
            :OLD.indicator_id, :OLD.report_year,
            :OLD.observation_value, :NEW.observation_value,
            'UPDATE', USER, SYSTIMESTAMP
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_observation_history;

SAVEPOINT history_test;

UPDATE tourism_observations
SET observation_value = observation_value + 100
WHERE observation_id = 1;

SELECT observation_id, old_value, new_value,
       action_type, changed_by, changed_at
FROM tourism_history
WHERE observation_id = 1
ORDER BY history_id DESC;

ROLLBACK TO history_test;

SELECT constraint_name, search_condition_vc
FROM user_constraints
WHERE table_name = 'TOURISM_ALERTS'
AND constraint_name IN (
    'CHK_ALERT_SEVERITY',
    'CHK_ALERT_STATUS',
    'CHK_ALERT_TYPE'
);


CREATE OR REPLACE TRIGGER trg_tourism_alert
AFTER UPDATE OF observation_value
ON tourism_observations
FOR EACH ROW
BEGIN
    IF :OLD.observation_value > 0
       AND :NEW.observation_value <= :OLD.observation_value * 0.8 THEN

        INSERT INTO tourism_alerts (
            country_id, indicator_id, report_year,
            alert_type, alert_message, growth_rate,
            severity, status, created_at
        )
        VALUES (
            :NEW.country_id, :NEW.indicator_id,
            :NEW.report_year,
            'DECLINE', 'Observation reduced by 20% or more.',
            ROUND((:NEW.observation_value - :OLD.observation_value)
                  / :OLD.observation_value * 100, 2),
            'HIGH', 'PENDING', SYSTIMESTAMP
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_tourism_alert;

SAVEPOINT alert_test;

UPDATE tourism_observations
SET observation_value = observation_value * 0.7
WHERE observation_id = 1;

SELECT alert_type, growth_rate, severity, status
FROM tourism_alerts
ORDER BY alert_id DESC;

ROLLBACK TO alert_test;