
CREATE OR REPLACE VIEW v_ai_batches AS
SELECT batch_code, site_name, status, class_name, last_tvc_est, minutes_to_spoil
FROM   v_batch_status
WHERE  is_reference = 'N';

CREATE OR REPLACE VIEW v_ai_freshness_hourly AS
SELECT h.hour_no, h.avg_tvc, c.class_name, h.avg_temperature_c, h.avg_humidity_pct,
       h.avg_mq135, h.avg_mq136, h.avg_mq137, h.avg_mq138, h.avg_mq4
FROM   v_hourly_profile h
JOIN   freshness_classes c ON c.class_id = h.class_id;

CREATE OR REPLACE VIEW v_ai_class_summary AS
SELECT class_name, first_minute, last_minute, minutes_in_class, hours_in_class, avg_tvc
FROM   v_q1_class_timeline;

CREATE OR REPLACE VIEW v_ai_sensor_correlation AS
SELECT sensor_code, target_gases, corr_with_tvc, zero_reading_pct
FROM   v_q2_sensor_correlation;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT b.batch_code, a.alert_type, a.severity, a.status, a.created_at,
       ROUND((a.ack_at - a.created_at) * 1440, 1) AS ack_minutes
FROM   spoilage_alerts a
JOIN   beef_batches b ON b.batch_id = a.batch_id;

CREATE OR REPLACE VIEW v_ai_model_accuracy AS
SELECT method_code, feature_name, mae, rmse, class_accuracy_pct, is_active, test_minutes
FROM   prediction_models
WHERE  trained_at = (SELECT MAX(trained_at) FROM prediction_models);

CREATE OR REPLACE VIEW v_ai_data_quality AS
SELECT category, item AS reason_code, row_count
FROM   v_q7_data_quality;

GRANT SELECT ON v_ai_batches            TO ai_reader_py;
GRANT SELECT ON v_ai_freshness_hourly   TO ai_reader_py;
GRANT SELECT ON v_ai_class_summary      TO ai_reader_py;
GRANT SELECT ON v_ai_sensor_correlation TO ai_reader_py;
GRANT SELECT ON v_ai_alerts             TO ai_reader_py;
GRANT SELECT ON v_ai_model_accuracy     TO ai_reader_py;
GRANT SELECT ON v_ai_data_quality       TO ai_reader_py;
