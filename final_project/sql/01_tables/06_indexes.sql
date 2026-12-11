
CREATE UNIQUE INDEX uq_spoilage_alerts_open
    ON spoilage_alerts (CASE WHEN status = 'OPEN' THEN batch_id END,
                        CASE WHEN status = 'OPEN' THEN alert_type END);

CREATE UNIQUE INDEX uq_prediction_models_active
    ON prediction_models (CASE WHEN is_active = 'Y' THEN 'Y' END);

CREATE INDEX ix_readings_session   ON sensor_readings (session_id, minute_no);
CREATE INDEX ix_readings_load_run  ON sensor_readings (load_run_id);
CREATE INDEX ix_alerts_batch       ON spoilage_alerts (batch_id, status);
CREATE INDEX ix_decisions_batch    ON batch_decisions (batch_id, decision_type);
CREATE INDEX ix_sessions_batch     ON monitoring_sessions (batch_id, status);
CREATE INDEX ix_sessions_device    ON monitoring_sessions (device_id, status);
CREATE INDEX ix_batches_site       ON beef_batches (site_id, status);
CREATE INDEX ix_rejects_run        ON load_rejects (load_run_id, reason_code);
CREATE INDEX ix_stg_run            ON stg_beef_readings (load_run_id);
