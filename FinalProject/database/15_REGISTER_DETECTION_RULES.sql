
-- ============================================================
-- NTAIMS - REGISTER DETECTION RULES
-- Business Rule 4: Automatic threat detection
-- Created by: nta_admin (USER_ID = 1)
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;

    PROCEDURE ADD_RULE (
        p_rule_name       IN VARCHAR2,
        p_description     IN VARCHAR2,
        p_condition_type  IN VARCHAR2,
        p_threshold       IN NUMBER,
        p_severity        IN VARCHAR2
    )
    IS
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM DETECTION_RULES
        WHERE RULE_NAME = p_rule_name;

        IF v_count = 0 THEN
            INSERT INTO DETECTION_RULES (
                RULE_NAME,
                DESCRIPTION,
                CONDITION_TYPE,
                THRESHOLD_VALUE,
                SEVERITY,
                IS_ACTIVE,
                CREATED_BY,
                CREATED_AT
            )
            VALUES (
                p_rule_name,
                p_description,
                p_condition_type,
                p_threshold,
                p_severity,
                'Y',
                1,
                SYSTIMESTAMP
            );

            DBMS_OUTPUT.PUT_LINE('Registered: ' || p_rule_name);
        ELSE
            DBMS_OUTPUT.PUT_LINE('Already exists: ' || p_rule_name);
        END IF;
    END ADD_RULE;

BEGIN
    -- Verify active administrator
    NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
        1,
        'SYSTEM_ADMINISTRATOR'
    );

    ADD_RULE(
        'HIGH_FLOW_VOLUME',
        'Detects unusually high network flow byte rates.',
        'FLOW_BYTES_PER_S',
        15500000,
        'HIGH'
    );

    ADD_RULE(
        'HIGH_PACKET_RATE',
        'Detects unusually high network packet rates.',
        'FLOW_PACKETS_PER_S',
        2000000,
        'HIGH'
    );

    ADD_RULE(
        'LONG_CONNECTION_DURATION',
        'Detects unusually long network flow durations.',
        'FLOW_DURATION',
        117700000,
        'MEDIUM'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('DETECTION RULE REGISTRATION COMPLETED.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- Verify registered rules
SELECT
    RULE_ID,
    RULE_NAME,
    CONDITION_TYPE,
    THRESHOLD_VALUE,
    SEVERITY,
    IS_ACTIVE,
    CREATED_BY
FROM DETECTION_RULES
ORDER BY RULE_ID;
