
CREATE OR REPLACE VIEW v_alert_list AS
SELECT a.alert_id, b.batch_code, b.site_id, s.site_code, a.alert_type, a.severity,
       a.status, a.message, a.created_at, a.ack_at, a.closed_at, a.close_note
FROM   spoilage_alerts a
JOIN   beef_batches b ON b.batch_id = a.batch_id
JOIN   sites s        ON s.site_id  = b.site_id;

CREATE OR REPLACE VIEW v_device_list AS
SELECT d.device_id, d.serial_no, st.site_code, d.status, d.last_calibrated_at,
       ms.session_id AS open_session_id, b.batch_code AS monitoring_batch
FROM   sensor_devices d
JOIN   sites st                       ON st.site_id = d.site_id
LEFT JOIN monitoring_sessions ms      ON ms.device_id = d.device_id AND ms.status = 'OPEN'
LEFT JOIN beef_batches b              ON b.batch_id = ms.batch_id;

CREATE OR REPLACE VIEW v_open_sessions AS
SELECT ms.session_id, b.batch_code, b.site_id, d.serial_no, ms.reading_count,
       (SELECT MAX(r.minute_no) FROM sensor_readings r WHERE r.session_id = ms.session_id) AS last_minute
FROM   monitoring_sessions ms
JOIN   beef_batches b   ON b.batch_id = ms.batch_id
JOIN   sensor_devices d ON d.device_id = ms.device_id
WHERE  ms.status = 'OPEN';

CREATE OR REPLACE VIEW v_recent_readings AS
SELECT r.reading_id, b.batch_code, r.minute_no, r.temperature_c, r.humidity_pct, r.mq135,
       r.tvc_est, c.class_name, r.quality_flag, r.read_at
FROM   sensor_readings r
JOIN   monitoring_sessions ms ON ms.session_id = r.session_id
JOIN   beef_batches b         ON b.batch_id = ms.batch_id
LEFT JOIN freshness_classes c ON c.class_id = r.class_id
WHERE  r.source = 'LIVE';

CREATE OR REPLACE VIEW v_user_list AS
SELECT u.user_id, u.username, u.full_name, r.role_code, s.site_code, u.status, u.last_login_at
FROM   app_users u
JOIN   roles r      ON r.role_id = u.role_id
LEFT JOIN sites s   ON s.site_id = u.site_id;

CREATE OR REPLACE VIEW v_decision_list AS
SELECT d.decision_id, b.batch_code, d.decision_type, u.username AS decided_by,
       d.decided_at, d.reason, d.weight_kg, d.valid_until
FROM   batch_decisions d
JOIN   beef_batches b ON b.batch_id = d.batch_id
JOIN   app_users u    ON u.user_id = d.decided_by;

CREATE OR REPLACE VIEW v_load_runs AS
SELECT load_run_id, file_name, started_at, finished_at, rows_read, rows_loaded,
       rows_rejected, rows_zero_flag, rows_spike_flag, status, message
FROM   load_runs;

CREATE OR REPLACE VIEW v_audit_recent AS
SELECT audit_id, changed_at, changed_by, db_user, action, table_name, record_id,
       old_value, new_value, note
FROM   audit_log;

CREATE OR REPLACE VIEW v_model_list AS
SELECT model_id, method_code, feature_name, intercept, slope, train_to_min, test_from_min,
       test_minutes, mae, rmse, class_accuracy_pct, is_active, trained_at
FROM   prediction_models
WHERE  model_id IN (SELECT MAX(model_id) FROM prediction_models GROUP BY method_code);

CREATE OR REPLACE VIEW v_question_log AS
SELECT q.query_id, q.asked_at, u.username AS asked_by, q.question, q.scope_label,
       q.source_view, q.answer
FROM   ai_query_log q
JOIN   app_users u ON u.user_id = q.asked_by;

CREATE OR REPLACE VIEW v_class_list AS
SELECT class_id, class_name, tvc_min, tvc_max, sale_policy, advice
FROM   freshness_classes;
