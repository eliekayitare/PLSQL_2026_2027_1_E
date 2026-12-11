
CREATE TABLE spoilage_alerts (
    alert_id     NUMBER GENERATED ALWAYS AS IDENTITY,
    batch_id     NUMBER         NOT NULL,
    reading_id   NUMBER,
    alert_type   VARCHAR2(20)   NOT NULL,
    severity     VARCHAR2(10)   NOT NULL,
    message      VARCHAR2(400)  NOT NULL,
    status       VARCHAR2(12)   DEFAULT 'OPEN' NOT NULL,
    created_at   DATE           DEFAULT SYSDATE NOT NULL,
    ack_by       NUMBER,
    ack_at       DATE,
    closed_by    NUMBER,
    closed_at    DATE,
    close_note   VARCHAR2(400),
    CONSTRAINT pk_spoilage_alerts PRIMARY KEY (alert_id),
    CONSTRAINT fk_spoilage_alerts_batches FOREIGN KEY (batch_id) REFERENCES beef_batches (batch_id),
    CONSTRAINT fk_spoilage_alerts_readings FOREIGN KEY (reading_id) REFERENCES sensor_readings (reading_id),
    CONSTRAINT fk_spoilage_alerts_ack_users FOREIGN KEY (ack_by) REFERENCES app_users (user_id),
    CONSTRAINT fk_spoilage_alerts_close_users FOREIGN KEY (closed_by) REFERENCES app_users (user_id),
    CONSTRAINT ck_spoilage_alerts_type CHECK (alert_type IN ('CLASS_UP', 'SPOILED', 'PREDICTED_SPOIL', 'HIGH_TEMP', 'SENSOR_FAULT')),
    CONSTRAINT ck_spoilage_alerts_severity CHECK (severity IN ('INFO', 'WARNING', 'CRITICAL')),
    CONSTRAINT ck_spoilage_alerts_status CHECK (status IN ('OPEN', 'ACKNOWLEDGED', 'CLOSED'))
);

CREATE TABLE batch_decisions (
    decision_id        NUMBER GENERATED ALWAYS AS IDENTITY,
    batch_id           NUMBER        NOT NULL,
    decision_type      VARCHAR2(15)  NOT NULL,
    decided_by         NUMBER        NOT NULL,
    decided_at         DATE          DEFAULT SYSDATE NOT NULL,
    reason             VARCHAR2(400),
    weight_kg          NUMBER(8,2),
    class_at_decision  NUMBER,
    valid_until        DATE,
    CONSTRAINT pk_batch_decisions PRIMARY KEY (decision_id),
    CONSTRAINT fk_batch_decisions_batches FOREIGN KEY (batch_id) REFERENCES beef_batches (batch_id),
    CONSTRAINT fk_batch_decisions_app_users FOREIGN KEY (decided_by) REFERENCES app_users (user_id),
    CONSTRAINT fk_batch_decisions_classes FOREIGN KEY (class_at_decision) REFERENCES freshness_classes (class_id),
    CONSTRAINT ck_batch_decisions_type CHECK (decision_type IN ('APPROVE_SALE', 'SELL', 'QUARANTINE', 'RELEASE', 'DISPOSE')),
    CONSTRAINT ck_batch_decisions_weight CHECK (weight_kg IS NULL OR weight_kg > 0)
);

CREATE TABLE prediction_models (
    model_id            NUMBER GENERATED ALWAYS AS IDENTITY,
    method_code         VARCHAR2(20)  NOT NULL,
    feature_name        VARCHAR2(20)  NOT NULL,
    slope               NUMBER        NOT NULL,
    intercept           NUMBER        NOT NULL,
    train_to_min        NUMBER        NOT NULL,
    test_from_min       NUMBER        NOT NULL,
    test_minutes        NUMBER,
    mae                 NUMBER(8,4),
    rmse                NUMBER(8,4),
    class_accuracy_pct  NUMBER(5,1),
    is_active           CHAR(1)       DEFAULT 'N' NOT NULL,
    trained_at          DATE          DEFAULT SYSDATE NOT NULL,
    trained_by          NUMBER        NOT NULL,
    CONSTRAINT pk_prediction_models PRIMARY KEY (model_id),
    CONSTRAINT fk_prediction_models_app_users FOREIGN KEY (trained_by) REFERENCES app_users (user_id),
    CONSTRAINT ck_prediction_models_method CHECK (method_code IN ('TIME_TREND', 'SENSOR_REGRESSION')),
    CONSTRAINT ck_prediction_models_active CHECK (is_active IN ('Y', 'N')),
    CONSTRAINT ck_prediction_models_split CHECK (train_to_min < test_from_min)
);

CREATE TABLE tvc_predictions (
    prediction_id       NUMBER GENERATED ALWAYS AS IDENTITY,
    batch_id            NUMBER       NOT NULL,
    session_id          NUMBER       NOT NULL,
    model_id            NUMBER       NOT NULL,
    made_at             DATE         DEFAULT SYSDATE NOT NULL,
    tvc_est_now         NUMBER(6,3),
    minutes_to_spoil    NUMBER,
    predicted_class_id  NUMBER,
    CONSTRAINT pk_tvc_predictions PRIMARY KEY (prediction_id),
    CONSTRAINT fk_tvc_predictions_batches FOREIGN KEY (batch_id) REFERENCES beef_batches (batch_id),
    CONSTRAINT fk_tvc_predictions_sessions FOREIGN KEY (session_id) REFERENCES monitoring_sessions (session_id),
    CONSTRAINT fk_tvc_predictions_models FOREIGN KEY (model_id) REFERENCES prediction_models (model_id),
    CONSTRAINT fk_tvc_predictions_classes FOREIGN KEY (predicted_class_id) REFERENCES freshness_classes (class_id),
    CONSTRAINT ck_tvc_predictions_minutes CHECK (minutes_to_spoil IS NULL OR minutes_to_spoil >= 0)
);

CREATE TABLE audit_log (
    audit_id     NUMBER GENERATED ALWAYS AS IDENTITY,
    changed_at   TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
    changed_by   VARCHAR2(128)  NOT NULL,
    db_user      VARCHAR2(128)  DEFAULT USER NOT NULL,
    action       VARCHAR2(15)   NOT NULL,
    table_name   VARCHAR2(30)   NOT NULL,
    record_id    VARCHAR2(40),
    old_value    VARCHAR2(400),
    new_value    VARCHAR2(400),
    note         VARCHAR2(400),
    CONSTRAINT pk_audit_log PRIMARY KEY (audit_id),
    CONSTRAINT ck_audit_log_action CHECK (action IN ('INSERT', 'UPDATE', 'APPROVE', 'SELL', 'QUARANTINE',
                                                     'RELEASE', 'DISPOSE', 'LOGIN', 'LOAD', 'TRAIN'))
);
