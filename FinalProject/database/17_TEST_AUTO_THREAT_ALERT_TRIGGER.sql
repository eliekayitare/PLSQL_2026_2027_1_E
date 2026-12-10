
-- ============================================================
-- NTAIMS
-- File: 17_TEST_AUTO_THREAT_ALERT_TRIGGER.sql
-- Purpose: Test automatic threat alert generation.
-- Rule: Business Rule 4
-- IMPORTANT: This test ends with ROLLBACK.
--            No test records are permanently saved.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    V_STAGING_ID NUMBER;
    V_TRAFFIC_ID NUMBER;
    V_ALERT_COUNT NUMBER;
    V_SOURCE_ROW NUMBER;
BEGIN
    -- Find an unused source row number in batch 1.
    SELECT NVL(MAX(SOURCE_ROW_NUMBER), 0) + 1
    INTO V_SOURCE_ROW
    FROM STAGING_TRAFFIC
    WHERE BATCH_ID = 1;

    -- Create temporary staging record.
    INSERT INTO STAGING_TRAFFIC (
        BATCH_ID,
        SOURCE_ROW_NUMBER,
        PROCESSING_STATUS,
        STAGED_AT
    )
    VALUES (
        1,
        V_SOURCE_ROW,
        'ACCEPTED',
        SYSTIMESTAMP
    )
    RETURNING STAGING_ID INTO V_STAGING_ID;

    -- Insert traffic above the HIGH_FLOW_VOLUME threshold.
    INSERT INTO TRAFFIC_RECORDS (
        STAGING_ID,
        BATCH_ID,
        FLOW_BYTES_PER_S,
        ACTUAL_LABEL,
        CREATED_AT
    )
    VALUES (
        V_STAGING_ID,
        1,
        16000000,
        'BENIGN',
        SYSTIMESTAMP
    )
    RETURNING TRAFFIC_ID INTO V_TRAFFIC_ID;

    -- Verify automatic alert generation.
    SELECT COUNT(*)
    INTO V_ALERT_COUNT
    FROM ALERTS
    WHERE TRAFFIC_ID = V_TRAFFIC_ID
      AND RULE_ID = 1;

    DBMS_OUTPUT.PUT_LINE('Temporary staging ID: ' || V_STAGING_ID);
    DBMS_OUTPUT.PUT_LINE('Temporary traffic ID: ' || V_TRAFFIC_ID);
    DBMS_OUTPUT.PUT_LINE(
        'Generated HIGH_FLOW_VOLUME alerts: ' || V_ALERT_COUNT
    );

    IF V_ALERT_COUNT = 1 THEN
        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Automatic threat alert generated.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20050,
            'Expected alert was not generated.'
        );
    END IF;

    -- Remove temporary staging, traffic and alert records.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'ROLLBACK COMPLETED: Test data removed.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- Expected: the test reports one generated alert,
-- followed by successful rollback.
