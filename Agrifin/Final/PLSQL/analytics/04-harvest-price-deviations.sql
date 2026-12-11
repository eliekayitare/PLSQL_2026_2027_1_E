CREATE OR REPLACE VIEW v_recent_harvest_price_deviations AS
SELECT COUNT(*) AS deviation_count,
       MAX(attempted_at) AS latest_attempted_at
FROM harvest_price_deviation_log
WHERE attempted_at >= SYSTIMESTAMP - INTERVAL '30' DAY;
