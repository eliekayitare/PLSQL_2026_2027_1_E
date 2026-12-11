
SET SERVEROUTPUT ON;

PROMPT ==========================================
PROMPT NTAIMS WEBSITE SUPPORT OBJECTS
PROMPT ==========================================

-- ------------------------------------------------
-- 1. DATABASE PERMISSION PACKAGE
-- ------------------------------------------------

CREATE OR REPLACE PACKAGE NTAIMS_WEB_SECURITY_PKG AS

    PROCEDURE CHECK_ACTIVE_USER(
        P_USER_ID IN NUMBER
    );

    PROCEDURE CHECK_PERMISSION(
        P_USER_ID   IN NUMBER,
        P_PERMISSION IN VARCHAR2
    );

END NTAIMS_WEB_SECURITY_PKG;
/

CREATE OR REPLACE PACKAGE BODY NTAIMS_WEB_SECURITY_PKG AS

    PROCEDURE CHECK_ACTIVE_USER(
        P_USER_ID IN NUMBER
    ) IS
        V_STATUS APP_USERS.ACCOUNT_STATUS%TYPE;
    BEGIN
        SELECT ACCOUNT_STATUS
        INTO V_STATUS
        FROM APP_USERS
        WHERE USER_ID = P_USER_ID;

        IF UPPER(V_STATUS) <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20051,
                'Access denied: this account is inactive.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20052,
                'Access denied: the user account does not exist.'
            );
    END CHECK_ACTIVE_USER;


    PROCEDURE CHECK_PERMISSION(
        P_USER_ID   IN NUMBER,
        P_PERMISSION IN VARCHAR2
    ) IS
        V_PERMISSION VARCHAR2(100);
        V_ROLE_COUNT NUMBER;
        V_ALLOWED    NUMBER := 0;
    BEGIN
        V_PERMISSION := UPPER(TRIM(P_PERMISSION));

        CHECK_ACTIVE_USER(P_USER_ID);

        SELECT COUNT(*)
        INTO V_ROLE_COUNT
        FROM USER_ROLES UR
        JOIN ROLES R
          ON R.ROLE_ID = UR.ROLE_ID
        WHERE UR.USER_ID = P_USER_ID;

        IF V_ROLE_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20053,
                'Access denied: no system role is assigned to this user.'
            );
        END IF;

        -- System Administrator permissions.
        SELECT COUNT(*)
        INTO V_ALLOWED
        FROM USER_ROLES UR
        JOIN ROLES R
          ON R.ROLE_ID = UR.ROLE_ID
        WHERE UR.USER_ID = P_USER_ID
          AND R.ROLE_NAME = 'SYSTEM_ADMINISTRATOR';

        IF V_ALLOWED > 0 THEN
            RETURN;
        END IF;

        -- Security Analyst permissions.
        IF V_PERMISSION IN (
            'VIEW_DASHBOARD',
            'VIEW_TRAFFIC',
            'VIEW_PREDICTIONS',
            'VIEW_ANALYTICS',
            'VIEW_ALERTS',
            'VIEW_INCIDENTS',
            'VIEW_AUDIT',
            'VIEW_REPORTS',
            'ASK_SYSTEM',
            'MANAGE_ALERTS',
            'INVESTIGATE_INCIDENTS'
        ) THEN
            SELECT COUNT(*)
            INTO V_ALLOWED
            FROM USER_ROLES UR
            JOIN ROLES R
              ON R.ROLE_ID = UR.ROLE_ID
            WHERE UR.USER_ID = P_USER_ID
              AND R.ROLE_NAME = 'SECURITY_ANALYST';

            IF V_ALLOWED > 0 THEN
                RETURN;
            END IF;
        END IF;

        -- Auditor permissions are read-only.
        IF V_PERMISSION IN (
            'VIEW_DASHBOARD',
            'VIEW_TRAFFIC',
            'VIEW_PREDICTIONS',
            'VIEW_ANALYTICS',
            'VIEW_ALERTS',
            'VIEW_INCIDENTS',
            'VIEW_AUDIT',
            'VIEW_REPORTS',
            'ASK_SYSTEM'
        ) THEN
            SELECT COUNT(*)
            INTO V_ALLOWED
            FROM USER_ROLES UR
            JOIN ROLES R
              ON R.ROLE_ID = UR.ROLE_ID
            WHERE UR.USER_ID = P_USER_ID
              AND R.ROLE_NAME = 'AUDITOR';

            IF V_ALLOWED > 0 THEN
                RETURN;
            END IF;
        END IF;

        RAISE_APPLICATION_ERROR(
            -20054,
            'Access denied: your assigned role cannot perform this action.'
        );

    END CHECK_PERMISSION;

END NTAIMS_WEB_SECURITY_PKG;
/

SHOW ERRORS PACKAGE NTAIMS_WEB_SECURITY_PKG;
SHOW ERRORS PACKAGE BODY NTAIMS_WEB_SECURITY_PKG;


-- ------------------------------------------------
-- 2. APPROVED READ-ONLY CHATBOT VIEWS
-- ------------------------------------------------

CREATE OR REPLACE VIEW NTAIMS_V_ATTACK_SUMMARY AS
SELECT
    ACTUAL_LABEL AS ATTACK_LABEL,
    COUNT(*) AS RECORD_COUNT
FROM TRAFFIC_RECORDS
WHERE ACTUAL_LABEL IS NOT NULL
  AND UPPER(ACTUAL_LABEL) <> 'BENIGN'
GROUP BY ACTUAL_LABEL;
/

CREATE OR REPLACE VIEW NTAIMS_V_MALICIOUS_PORTS AS
SELECT
    DESTINATION_PORT,
    COUNT(*) AS RECORD_COUNT
FROM TRAFFIC_RECORDS
WHERE DESTINATION_PORT IS NOT NULL
  AND ACTUAL_LABEL IS NOT NULL
  AND UPPER(ACTUAL_LABEL) <> 'BENIGN'
GROUP BY DESTINATION_PORT;
/

CREATE OR REPLACE VIEW NTAIMS_V_ATTACK_DURATION AS
SELECT
    ACTUAL_LABEL AS ATTACK_LABEL,
    ROUND(AVG(FLOW_DURATION), 2) AS AVG_DURATION
FROM TRAFFIC_RECORDS
WHERE ACTUAL_LABEL IS NOT NULL
  AND UPPER(ACTUAL_LABEL) <> 'BENIGN'
  AND FLOW_DURATION IS NOT NULL
GROUP BY ACTUAL_LABEL;
/

CREATE OR REPLACE VIEW NTAIMS_V_ALERT_SUMMARY AS
SELECT
    SEVERITY,
    COUNT(*) AS ALERT_COUNT
FROM ALERTS
GROUP BY SEVERITY;
/

CREATE OR REPLACE VIEW NTAIMS_V_INCIDENT_SUMMARY AS
SELECT
    INCIDENT_STATUS,
    COUNT(*) AS INCIDENT_COUNT
FROM INCIDENTS
GROUP BY INCIDENT_STATUS;
/

CREATE OR REPLACE VIEW NTAIMS_V_MODEL_PERFORMANCE AS
SELECT
    MODEL_NAME,
    MODEL_VERSION,
    ACCURACY,
    PRECISION_SCORE,
    RECALL_SCORE,
    F1_SCORE
FROM ML_MODELS;
/

PROMPT ==========================================
PROMPT VERIFY WEBSITE SUPPORT OBJECTS
PROMPT ==========================================

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'NTAIMS_WEB_SECURITY_PKG',
    'NTAIMS_V_ATTACK_SUMMARY',
    'NTAIMS_V_MALICIOUS_PORTS',
    'NTAIMS_V_ATTACK_DURATION',
    'NTAIMS_V_ALERT_SUMMARY',
    'NTAIMS_V_INCIDENT_SUMMARY',
    'NTAIMS_V_MODEL_PERFORMANCE'
)
ORDER BY OBJECT_TYPE, OBJECT_NAME;

PROMPT ==========================================
PROMPT PERMISSION PACKAGE AND VIEWS CREATED
PROMPT ==========================================
