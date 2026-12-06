CREATE TABLE incident_reports (
    report_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_incident_reports PRIMARY KEY,
    report_type       VARCHAR2(20)  CONSTRAINT nn_inc_type NOT NULL
                                    CONSTRAINT ck_inc_type CHECK (report_type IN ('CIRCUIT_INSPECTION', 'BREAKDOWN', 'PIT_SAFETY')),
    circuit_id        NUMBER(4)     CONSTRAINT fk_inc_circuit REFERENCES circuits (circuit_id),
    race_id           NUMBER(5)     CONSTRAINT fk_inc_race REFERENCES races (race_id),
    driver_id         NUMBER(5)     CONSTRAINT fk_inc_driver REFERENCES drivers (driver_id),
    constructor_id    NUMBER(6)     CONSTRAINT fk_inc_cons REFERENCES constructors (constructor_id),
    failure_category  VARCHAR2(20)  CONSTRAINT ck_inc_fail CHECK (failure_category IN ('ENGINE', 'GEARBOX', 'BRAKES', 'SUSPENSION', 'OTHER')),
    severity          VARCHAR2(10)  DEFAULT 'LOW' CONSTRAINT nn_inc_sev NOT NULL
                                    CONSTRAINT ck_inc_sev CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH')),
    description       VARCHAR2(1000),
    reported_by       NUMBER        CONSTRAINT nn_inc_by NOT NULL
                                    CONSTRAINT fk_inc_by REFERENCES app_users (user_id),
    report_status     VARCHAR2(10)  DEFAULT 'OPEN' CONSTRAINT nn_inc_status NOT NULL
                                    CONSTRAINT ck_inc_status CHECK (report_status IN ('OPEN', 'REVIEWED', 'CLOSED')),
    created_at        TIMESTAMP     DEFAULT SYSTIMESTAMP CONSTRAINT nn_inc_created NOT NULL
);

CREATE TABLE safety_alerts (
    alert_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_safety_alerts PRIMARY KEY,
    circuit_id      NUMBER(4)    CONSTRAINT nn_alert_circuit NOT NULL
                                 CONSTRAINT fk_alert_circuit REFERENCES circuits (circuit_id),
    race_id         NUMBER(5)    CONSTRAINT nn_alert_race NOT NULL
                                 CONSTRAINT fk_alert_race REFERENCES races (race_id),
    alert_type      VARCHAR2(20) DEFAULT 'HIGH_RISK' CONSTRAINT nn_alert_type NOT NULL,
    starters        NUMBER(3),
    collisions      NUMBER(3),
    collision_rate  NUMBER(5,2),
    message         VARCHAR2(300),
    alert_status    VARCHAR2(15) DEFAULT 'OPEN' CONSTRAINT nn_alert_status NOT NULL
                                 CONSTRAINT ck_alert_status CHECK (alert_status IN ('OPEN', 'ACKNOWLEDGED', 'CLOSED')),
    created_at      TIMESTAMP    DEFAULT SYSTIMESTAMP CONSTRAINT nn_alert_created NOT NULL
);

CREATE TABLE tech_notices (
    notice_id       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_tech_notices PRIMARY KEY,
    constructor_id  NUMBER(6)    CONSTRAINT nn_notice_cons NOT NULL
                                 CONSTRAINT fk_notice_cons REFERENCES constructors (constructor_id),
    race_id         NUMBER(5)    CONSTRAINT nn_notice_race NOT NULL
                                 CONSTRAINT fk_notice_race REFERENCES races (race_id),
    failure_count   NUMBER(2)    CONSTRAINT nn_notice_count NOT NULL,
    window_races    NUMBER(2)    DEFAULT 5 CONSTRAINT nn_notice_window NOT NULL,
    message         VARCHAR2(300),
    notice_status   VARCHAR2(10) DEFAULT 'ISSUED' CONSTRAINT nn_notice_status NOT NULL
                                 CONSTRAINT ck_notice_status CHECK (notice_status IN ('ISSUED', 'RESOLVED')),
    created_at      TIMESTAMP    DEFAULT SYSTIMESTAMP CONSTRAINT nn_notice_created NOT NULL
);

CREATE TABLE audit_log (
    audit_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit_log PRIMARY KEY,
    table_name   VARCHAR2(30)  CONSTRAINT nn_audit_table NOT NULL,
    record_key   VARCHAR2(100),
    action_type  VARCHAR2(10)  CONSTRAINT nn_audit_action NOT NULL
                               CONSTRAINT ck_audit_action CHECK (action_type IN ('INSERT', 'UPDATE', 'DELETE', 'OVERRIDE')),
    old_value    VARCHAR2(2000),
    new_value    VARCHAR2(2000),
    changed_by   VARCHAR2(100) CONSTRAINT nn_audit_by NOT NULL,
    audit_note   VARCHAR2(500),
    changed_at   TIMESTAMP     DEFAULT SYSTIMESTAMP CONSTRAINT nn_audit_at NOT NULL
);

CREATE TABLE rejected_rows (
    reject_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_rejected_rows PRIMARY KEY,
    source_file    VARCHAR2(60)   CONSTRAINT nn_rej_file NOT NULL,
    source_key     VARCHAR2(200),
    raw_data       VARCHAR2(4000),
    reject_reason  VARCHAR2(300)  CONSTRAINT nn_rej_reason NOT NULL,
    rejected_at    TIMESTAMP      DEFAULT SYSTIMESTAMP CONSTRAINT nn_rej_at NOT NULL
);

CREATE TABLE load_log (
    log_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_log PRIMARY KEY,
    source_file    VARCHAR2(60) CONSTRAINT nn_load_file NOT NULL,
    rows_staged    NUMBER(9)    CONSTRAINT nn_load_staged NOT NULL,
    rows_loaded    NUMBER(9)    CONSTRAINT nn_load_loaded NOT NULL,
    rows_rejected  NUMBER(9)    CONSTRAINT nn_load_rejected NOT NULL,
    rows_flagged   NUMBER(9)    DEFAULT 0 CONSTRAINT nn_load_flagged NOT NULL,
    run_at         TIMESTAMP    DEFAULT SYSTIMESTAMP CONSTRAINT nn_load_run NOT NULL
);

CREATE TABLE failure_predictions (
    prediction_id          NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_failure_predictions PRIMARY KEY,
    constructor_id         NUMBER(6)    CONSTRAINT nn_pred_cons NOT NULL
                                        CONSTRAINT fk_pred_cons REFERENCES constructors (constructor_id),
    circuit_id             NUMBER(4)    CONSTRAINT fk_pred_circuit REFERENCES circuits (circuit_id),
    target_year            NUMBER(4)    CONSTRAINT nn_pred_year NOT NULL,
    target_round           NUMBER(2),
    method_name            VARCHAR2(40) CONSTRAINT nn_pred_method NOT NULL,
    failure_probability    NUMBER(5,4)  CONSTRAINT nn_pred_prob NOT NULL
                                        CONSTRAINT ck_pred_prob CHECK (failure_probability BETWEEN 0 AND 1),
    risk_level             VARCHAR2(10) CONSTRAINT ck_pred_level CHECK (risk_level IN ('LOW', 'MEDIUM', 'HIGH')),
    created_at             TIMESTAMP    DEFAULT SYSTIMESTAMP CONSTRAINT nn_pred_created NOT NULL
);

SELECT COUNT(*) AS total_tables FROM user_tables;
SELECT table_name FROM user_tables ORDER BY table_name;
