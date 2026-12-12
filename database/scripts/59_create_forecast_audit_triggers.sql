-- ============================================================
-- CommodityIQ - Forecast and Alert Audit Triggers
-- Creates three row-level audit triggers using existing AUDIT_PKG.
-- The existing TRG_PRICE_ALERT_REVIEW_TIMESTAMP is preserved.
-- Run as COMMODITY_PROJECT using SQL Developer (F5).
-- ============================================================

SET DEFINE OFF;

CREATE OR REPLACE TRIGGER TRG_MODEL_RUNS_AUDIT
AFTER INSERT OR UPDATE OR DELETE ON MODEL_RUNS
FOR EACH ROW
DECLARE
    v_user_id       APP_USERS.USER_ID%TYPE;
    v_actor         AUDIT_LOG.ACTOR_USERNAME%TYPE;
    v_action        AUDIT_LOG.ACTION_TYPE%TYPE;
    v_record_key    AUDIT_LOG.RECORD_KEY%TYPE;
    v_old_values    CLOB;
    v_new_values    CLOB;
BEGIN
    v_actor := SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER');
    IF v_actor IS NULL THEN
        v_actor := SYS_CONTEXT('USERENV', 'SESSION_USER');
    END IF;

    BEGIN
        SELECT USER_ID
          INTO v_user_id
          FROM APP_USERS
         WHERE UPPER(USERNAME) = UPPER(v_actor);
    EXCEPTION
        WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
            v_user_id := NULL;
    END;

    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_key := TO_CHAR(:NEW.MODEL_RUN_ID);
        v_new_values := TO_CLOB(
            'MODEL_RUN_ID=' || :NEW.MODEL_RUN_ID ||
            '; MARKET_ID=' || :NEW.MARKET_ID ||
            '; COMMODITY_ID=' || :NEW.COMMODITY_ID ||
            '; MODEL_NAME=' || :NEW.MODEL_NAME ||
            '; ALGORITHM_NAME=' || :NEW.ALGORITHM_NAME ||
            '; STATUS=' || :NEW.STATUS
        );
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_key := TO_CHAR(:NEW.MODEL_RUN_ID);
        v_old_values := TO_CLOB(
            'STATUS=' || :OLD.STATUS || '; RMSE=' || TO_CHAR(:OLD.RMSE)
        );
        v_new_values := TO_CLOB(
            'STATUS=' || :NEW.STATUS || '; RMSE=' || TO_CHAR(:NEW.RMSE)
        );
    ELSE
        v_action := 'DELETE';
        v_record_key := TO_CHAR(:OLD.MODEL_RUN_ID);
        v_old_values := TO_CLOB(
            'MODEL_RUN_ID=' || :OLD.MODEL_RUN_ID ||
            '; MARKET_ID=' || :OLD.MARKET_ID ||
            '; COMMODITY_ID=' || :OLD.COMMODITY_ID ||
            '; MODEL_NAME=' || :OLD.MODEL_NAME ||
            '; STATUS=' || :OLD.STATUS
        );
    END IF;

    AUDIT_PKG.LOG_CHANGE(
        p_user_id          => v_user_id,
        p_actor_username   => v_actor,
        p_action_type      => v_action,
        p_object_name      => 'MODEL_RUNS',
        p_record_key       => v_record_key,
        p_old_values       => v_old_values,
        p_new_values       => v_new_values,
        p_event_description => 'Automatic audit trigger for model-run changes'
    );
END;
/

CREATE OR REPLACE TRIGGER TRG_PRICE_PREDICTIONS_AUDIT
AFTER INSERT OR UPDATE OR DELETE ON PRICE_PREDICTIONS
FOR EACH ROW
DECLARE
    v_user_id       APP_USERS.USER_ID%TYPE;
    v_actor         AUDIT_LOG.ACTOR_USERNAME%TYPE;
    v_action        AUDIT_LOG.ACTION_TYPE%TYPE;
    v_record_key    AUDIT_LOG.RECORD_KEY%TYPE;
    v_old_values    CLOB;
    v_new_values    CLOB;
BEGIN
    v_actor := SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER');
    IF v_actor IS NULL THEN
        v_actor := SYS_CONTEXT('USERENV', 'SESSION_USER');
    END IF;

    BEGIN
        SELECT USER_ID
          INTO v_user_id
          FROM APP_USERS
         WHERE UPPER(USERNAME) = UPPER(v_actor);
    EXCEPTION
        WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
            v_user_id := NULL;
    END;

    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_key := TO_CHAR(:NEW.PREDICTION_ID);
        v_new_values := TO_CLOB(
            'PREDICTION_ID=' || :NEW.PREDICTION_ID ||
            '; MODEL_RUN_ID=' || :NEW.MODEL_RUN_ID ||
            '; FORECAST_DATE=' || TO_CHAR(:NEW.FORECAST_DATE, 'YYYY-MM-DD') ||
            '; PREDICTED_PRICE=' || TO_CHAR(:NEW.PREDICTED_PRICE)
        );
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_key := TO_CHAR(:NEW.PREDICTION_ID);
        v_old_values := TO_CLOB(
            'PREDICTED_PRICE=' || TO_CHAR(:OLD.PREDICTED_PRICE) ||
            '; FORECAST_DATE=' || TO_CHAR(:OLD.FORECAST_DATE, 'YYYY-MM-DD')
        );
        v_new_values := TO_CLOB(
            'PREDICTED_PRICE=' || TO_CHAR(:NEW.PREDICTED_PRICE) ||
            '; FORECAST_DATE=' || TO_CHAR(:NEW.FORECAST_DATE, 'YYYY-MM-DD')
        );
    ELSE
        v_action := 'DELETE';
        v_record_key := TO_CHAR(:OLD.PREDICTION_ID);
        v_old_values := TO_CLOB(
            'PREDICTION_ID=' || :OLD.PREDICTION_ID ||
            '; MODEL_RUN_ID=' || :OLD.MODEL_RUN_ID ||
            '; FORECAST_DATE=' || TO_CHAR(:OLD.FORECAST_DATE, 'YYYY-MM-DD') ||
            '; PREDICTED_PRICE=' || TO_CHAR(:OLD.PREDICTED_PRICE)
        );
    END IF;

    AUDIT_PKG.LOG_CHANGE(
        p_user_id          => v_user_id,
        p_actor_username   => v_actor,
        p_action_type      => v_action,
        p_object_name      => 'PRICE_PREDICTIONS',
        p_record_key       => v_record_key,
        p_old_values       => v_old_values,
        p_new_values       => v_new_values,
        p_event_description => 'Automatic audit trigger for forecast-prediction changes'
    );
END;
/

CREATE OR REPLACE TRIGGER TRG_PRICE_ALERTS_AUDIT
AFTER INSERT OR UPDATE OR DELETE ON PRICE_ALERTS
FOR EACH ROW
DECLARE
    v_user_id       APP_USERS.USER_ID%TYPE;
    v_actor         AUDIT_LOG.ACTOR_USERNAME%TYPE;
    v_action        AUDIT_LOG.ACTION_TYPE%TYPE;
    v_record_key    AUDIT_LOG.RECORD_KEY%TYPE;
    v_old_values    CLOB;
    v_new_values    CLOB;
BEGIN
    v_actor := SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER');
    IF v_actor IS NULL THEN
        v_actor := SYS_CONTEXT('USERENV', 'SESSION_USER');
    END IF;

    BEGIN
        SELECT USER_ID
          INTO v_user_id
          FROM APP_USERS
         WHERE UPPER(USERNAME) = UPPER(v_actor);
    EXCEPTION
        WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
            v_user_id := NULL;
    END;

    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_key := TO_CHAR(:NEW.ALERT_ID);
        v_new_values := TO_CLOB(
            'ALERT_ID=' || :NEW.ALERT_ID ||
            '; PREDICTION_ID=' || NVL(TO_CHAR(:NEW.PREDICTION_ID), 'NULL') ||
            '; ALERT_TYPE=' || :NEW.ALERT_TYPE ||
            '; SEVERITY=' || :NEW.SEVERITY ||
            '; STATUS=' || :NEW.STATUS
        );
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_key := TO_CHAR(:NEW.ALERT_ID);
        v_old_values := TO_CLOB(
            'STATUS=' || :OLD.STATUS || '; SEVERITY=' || :OLD.SEVERITY
        );
        v_new_values := TO_CLOB(
            'STATUS=' || :NEW.STATUS || '; SEVERITY=' || :NEW.SEVERITY
        );
    ELSE
        v_action := 'DELETE';
        v_record_key := TO_CHAR(:OLD.ALERT_ID);
        v_old_values := TO_CLOB(
            'ALERT_ID=' || :OLD.ALERT_ID ||
            '; PREDICTION_ID=' || NVL(TO_CHAR(:OLD.PREDICTION_ID), 'NULL') ||
            '; ALERT_TYPE=' || :OLD.ALERT_TYPE ||
            '; SEVERITY=' || :OLD.SEVERITY ||
            '; STATUS=' || :OLD.STATUS
        );
    END IF;

    AUDIT_PKG.LOG_CHANGE(
        p_user_id          => v_user_id,
        p_actor_username   => v_actor,
        p_action_type      => v_action,
        p_object_name      => 'PRICE_ALERTS',
        p_record_key       => v_record_key,
        p_old_values       => v_old_values,
        p_new_values       => v_new_values,
        p_event_description => 'Automatic audit trigger for price-alert changes'
    );
END;
/

SHOW ERRORS TRIGGER TRG_MODEL_RUNS_AUDIT;
SHOW ERRORS TRIGGER TRG_PRICE_PREDICTIONS_AUDIT;
SHOW ERRORS TRIGGER TRG_PRICE_ALERTS_AUDIT;

-- Verify all four enabled triggers, including the existing timestamp trigger.
SELECT TRIGGER_NAME, TABLE_NAME, STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_PRICE_ALERT_REVIEW_TIMESTAMP',
    'TRG_MODEL_RUNS_AUDIT',
    'TRG_PRICE_PREDICTIONS_AUDIT',
    'TRG_PRICE_ALERTS_AUDIT'
)
ORDER BY TABLE_NAME, TRIGGER_NAME;
