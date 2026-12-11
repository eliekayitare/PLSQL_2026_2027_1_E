SET SERVEROUTPUT ON;

INSERT INTO fishing_zones (
    district_id,
    zone_name,
    status,
    restriction_reason
)
SELECT district_id,
       district_name || ' - DEMO Zone',
       'UNASSESSED',
       'Demonstration zone; not officially assessed'
FROM districts d
WHERE NOT EXISTS (
    SELECT 1
    FROM fishing_zones z
    WHERE z.district_id = d.district_id
    AND z.zone_name = d.district_name || ' - DEMO Zone'
);

COMMIT;




-- Demonstration weather risk thresholds

INSERT INTO risk_thresholds (
    metric_name,
    caution_value,
    danger_value,
    unit,
    interval_seconds,
    threshold_basis,
    status
)
VALUES (
    'WIND_SPEED_10M',
    20,
    35,
    'km/h',
    NULL,
    'DEMO ONLY - Unvalidated testing threshold',
    'ACTIVE'
);

INSERT INTO risk_thresholds (
    metric_name,
    caution_value,
    danger_value,
    unit,
    interval_seconds,
    threshold_basis,
    status
)
VALUES (
    'WIND_GUSTS_10M',
    30,
    45,
    'km/h',
    NULL,
    'DEMO ONLY - Unvalidated testing threshold',
    'ACTIVE'
);

INSERT INTO risk_thresholds (
    metric_name,
    caution_value,
    danger_value,
    unit,
    interval_seconds,
    threshold_basis,
    status
)
VALUES (
    'RAIN',
    10,
    25,
    'mm',
    3600,
    'DEMO ONLY - Unvalidated hourly rainfall threshold',
    'ACTIVE'
);

COMMIT;




SELECT threshold_id,
       metric_name,
       caution_value,
       danger_value,
       unit,
       interval_seconds,
       status
FROM risk_thresholds
ORDER BY threshold_id;



SELECT
    fn_get_weather_risk(
        'WIND_GUSTS_10M', 15, 'km/h', NULL
    ) AS test_low,

    fn_get_weather_risk(
        'WIND_GUSTS_10M', 35, 'km/h', NULL
    ) AS test_caution,

    fn_get_weather_risk(
        'WIND_GUSTS_10M', 50, 'km/h', NULL
    ) AS test_high,

    fn_get_weather_risk(
        'WIND_GUSTS_10M', NULL, 'km/h', NULL
    ) AS test_unknown

FROM dual;




SELECT
    fn_get_weather_risk(
        'RAIN', 30, 'mm', 3600
    ) AS hourly_test,

    fn_get_weather_risk(
        'RAIN', 30, 'mm', 900
    ) AS interval_test
FROM dual;