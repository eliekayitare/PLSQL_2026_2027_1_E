
-- ============================================================
-- NTAIMS - AUTOMATIC THREAT ALERT GENERATION
-- Business Rule 4
--
-- Automatically generates alerts when newly inserted traffic
-- records meet active detection-rule conditions.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUTO_THREAT_ALERT
AFTER INSERT ON TRAFFIC_RECORDS
FOR EACH ROW
BEGIN
    FOR R IN (
        SELECT RULE_ID,
               CONDITION_TYPE,
               THRESHOLD_VALUE,
               SEVERITY
        FROM DETECTION_RULES
        WHERE IS_ACTIVE = 'Y'
    )
    LOOP

        -- Rule 1: Unusually high flow byte rate
        IF R.CONDITION_TYPE = 'FLOW_BYTES_PER_S'
           AND R.THRESHOLD_VALUE IS NOT NULL
           AND :NEW.FLOW_BYTES_PER_S > R.THRESHOLD_VALUE
        THEN
            INSERT INTO ALERTS (
                TRAFFIC_ID,
                PREDICTION_ID,
                RULE_ID,
                SEVERITY,
                ALERT_STATUS,
                GENERATED_AT
            )
            VALUES (
                :NEW.TRAFFIC_ID,
                NULL,
                R.RULE_ID,
                R.SEVERITY,
                'NEW',
                SYSTIMESTAMP
            );

        -- Rule 2: Unusually high packet rate
        ELSIF R.CONDITION_TYPE = 'FLOW_PACKETS_PER_S'
              AND R.THRESHOLD_VALUE IS NOT NULL
              AND :NEW.FLOW_PACKETS_PER_S > R.THRESHOLD_VALUE
        THEN
            INSERT INTO ALERTS (
                TRAFFIC_ID,
                PREDICTION_ID,
                RULE_ID,
                SEVERITY,
                ALERT_STATUS,
                GENERATED_AT
            )
            VALUES (
                :NEW.TRAFFIC_ID,
                NULL,
                R.RULE_ID,
                R.SEVERITY,
                'NEW',
                SYSTIMESTAMP
            );

        -- Rule 3: Unusually long connection duration
        ELSIF R.CONDITION_TYPE = 'FLOW_DURATION'
              AND R.THRESHOLD_VALUE IS NOT NULL
              AND :NEW.FLOW_DURATION > R.THRESHOLD_VALUE
        THEN
            INSERT INTO ALERTS (
                TRAFFIC_ID,
                PREDICTION_ID,
                RULE_ID,
                SEVERITY,
                ALERT_STATUS,
                GENERATED_AT
            )
            VALUES (
                :NEW.TRAFFIC_ID,
                NULL,
                R.RULE_ID,
                R.SEVERITY,
                'NEW',
                SYSTIMESTAMP
            );
        END IF;

    END LOOP;
END;
/

-- Verify trigger
SELECT TRIGGER_NAME,
       TABLE_NAME,
       TRIGGERING_EVENT,
       STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_AUTO_THREAT_ALERT';
