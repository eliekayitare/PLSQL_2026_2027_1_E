-- ==================================================
-- 04_business_rules.sql
-- Business Rules and PL/SQL Validation
-- ==================================================

-- Step 4.9: Inspect existing business rule package

SELECT LINE, TEXT
FROM USER_SOURCE
WHERE NAME = 'BLOOD_ACCESS_RULE_PKG'
AND TYPE = 'PACKAGE BODY'
ORDER BY LINE;

-- Step 4.10: Inspect user audit trigger

SELECT LINE, TEXT
FROM USER_SOURCE
WHERE NAME = 'TRG_APP_USERS_AUDIT'
AND TYPE = 'TRIGGER'
ORDER BY LINE;



SELECT LINE, TRIM(TEXT) AS SOURCE_CODE
FROM USER_SOURCE
WHERE NAME = 'BLOOD_ACCESS_RULE_PKG'
AND TYPE = 'PACKAGE'
ORDER BY LINE;

SET SERVEROUTPUT ON;

BEGIN
    BLOOD_ACCESS_RULE_PKG.ASSERT_ROLE_ACCESS(
        22,
        'BLOOD_BANK_OFFICER',
        'TEST_REQUEST_APPROVAL'
    );

    DBMS_OUTPUT.PUT_LINE('PASS: Officer authorized.');
END;
/

BEGIN
    BLOOD_ACCESS_RULE_PKG.ASSERT_ROLE_ACCESS(
        24,
        'BLOOD_BANK_OFFICER',
        'TEST_REQUEST_APPROVAL'
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Unauthorized access allowed.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20012 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Unauthorized analyst blocked.'
            );
        ELSE
            RAISE;
        END IF;
END;
/

REATE OR REPLACE PACKAGE BLOOD_REQUEST_PKG AS

    PROCEDURE CREATE_REQUEST (
        P_USER_ID         IN NUMBER,
        P_FACILITY_ID     IN NUMBER,
        P_BLOOD_GROUP     IN VARCHAR2,
        P_REQUESTED_UNITS IN NUMBER,
        P_PRIORITY_LEVEL  IN VARCHAR2,
        P_REQUEST_ID      OUT NUMBER
    );

END BLOOD_REQUEST_PKG;
/

CREATE OR REPLACE PACKAGE BODY BLOOD_REQUEST_PKG AS

    PROCEDURE CREATE_REQUEST (
        P_USER_ID         IN NUMBER,
        P_FACILITY_ID     IN NUMBER,
        P_BLOOD_GROUP     IN VARCHAR2,
        P_REQUESTED_UNITS IN NUMBER,
        P_PRIORITY_LEVEL  IN VARCHAR2,
        P_REQUEST_ID      OUT NUMBER
    ) IS

        V_FACILITY_ID NUMBER;
        V_ACTIVE_YN CHAR(1);

    BEGIN

        -- BR01: Validate user role

        BLOOD_ACCESS_RULE_PKG.ASSERT_ROLE_ACCESS(
            P_USER_ID,
            'HOSPITAL_CLINICIAN',
            'CREATE_BLOOD_REQUEST'
        );

        -- BR02: Validate assigned facility

        SELECT FACILITY_ID
        INTO V_FACILITY_ID
        FROM APP_USERS
        WHERE USER_ID = P_USER_ID;

        IF V_FACILITY_ID IS NULL
           OR P_FACILITY_ID IS NULL
           OR V_FACILITY_ID <> P_FACILITY_ID THEN

            RAISE_APPLICATION_ERROR(
                -20101,
                'User is not assigned to this facility.'
            );

        END IF;

        SELECT ACTIVE_YN
        INTO V_ACTIVE_YN
        FROM FACILITIES
        WHERE FACILITY_ID = P_FACILITY_ID;

        IF NVL(V_ACTIVE_YN, 'N') <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                -20102,
                'Facility is inactive.'
            );
        END IF;

        -- BR03: Validate requested quantity

        IF P_REQUESTED_UNITS IS NULL
           OR P_REQUESTED_UNITS <= 0
           OR P_REQUESTED_UNITS <>
              TRUNC(P_REQUESTED_UNITS) THEN

            RAISE_APPLICATION_ERROR(
                -20103,
                'Requested units must be positive integers.'
            );

        END IF;

        -- BR04: Validate blood group

        IF P_BLOOD_GROUP IS NULL
           OR UPPER(TRIM(P_BLOOD_GROUP)) NOT IN (
            'A+', 'A-', 'B+', 'B-',
            'AB+', 'AB-', 'O+', 'O-'
        ) THEN

            RAISE_APPLICATION_ERROR(
                -20104,
                'Invalid blood group.'
            );

        END IF;

        -- BR05: Validate priority

        IF P_PRIORITY_LEVEL IS NULL
           OR UPPER(TRIM(P_PRIORITY_LEVEL)) NOT IN (
            'NORMAL', 'HIGH', 'URGENT'
        ) THEN

            RAISE_APPLICATION_ERROR(
                -20105,
                'Invalid priority level.'
            );

        END IF;

        -- Create simulated request

        INSERT INTO BLOOD_REQUESTS (
            REQUEST_REF,
            FACILITY_ID,
            REQUESTED_BY,
            BLOOD_GROUP,
            REQUESTED_UNITS,
            APPROVED_UNITS,
            PRIORITY_LEVEL,
            REQUEST_STATUS,
            DATA_SOURCE
        ) VALUES (
            'BR-' || RAWTOHEX(SYS_GUID()),
            P_FACILITY_ID,
            P_USER_ID,
            UPPER(TRIM(P_BLOOD_GROUP)),
            P_REQUESTED_UNITS,
            0,
            UPPER(TRIM(P_PRIORITY_LEVEL)),
            'PENDING',
            'SIMULATED'
        )
        RETURNING REQUEST_ID INTO P_REQUEST_ID;

    END CREATE_REQUEST;

END BLOOD_REQUEST_PKG;
/


SET SERVEROUTPUT ON;

DECLARE
    V_REQUEST_ID NUMBER;
BEGIN

    BLOOD_REQUEST_PKG.CREATE_REQUEST(
        P_USER_ID         => 23,
        P_FACILITY_ID     => 3971,
        P_BLOOD_GROUP     => 'O+',
        P_REQUESTED_UNITS => 5,
        P_PRIORITY_LEVEL  => 'NORMAL',
        P_REQUEST_ID      => V_REQUEST_ID
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Request created. ID = ' || V_REQUEST_ID
    );

END;
/

SELECT REQUEST_ID,
       REQUEST_REF,
       FACILITY_ID,
       REQUESTED_BY,
       BLOOD_GROUP,
       REQUESTED_UNITS,
       PRIORITY_LEVEL,
       REQUEST_STATUS,
       DATA_SOURCE
FROM BLOOD_REQUESTS
ORDER BY REQUEST_ID;


BEGIN
    DECLARE
        V_REQUEST_ID NUMBER;
    BEGIN

        BLOOD_REQUEST_PKG.CREATE_REQUEST(
            24, 3971, 'O+', 5,
            'NORMAL', V_REQUEST_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Unauthorized request allowed.'
        );

    END;

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20012 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Unauthorized analyst blocked.'
            );
        ELSE
            RAISE;
        END IF;
END;
/

SELECT NAME, TYPE, LINE, TEXT
FROM USER_ERRORS
WHERE NAME = 'BLOOD_REQUEST_PKG'
ORDER BY LINE;

COMMIT;

CREATE OR REPLACE PROCEDURE PR_REVIEW_BLOOD_REQUEST (
    P_USER_ID        IN NUMBER,
    P_REQUEST_ID     IN NUMBER,
    P_DECISION       IN VARCHAR2,
    P_APPROVED_UNITS IN NUMBER DEFAULT 0
) AS

    V_STATUS          VARCHAR2(20);
    V_REQUESTED_UNITS NUMBER;
    V_DATA_SOURCE     VARCHAR2(100);
    V_DECISION        VARCHAR2(20);

BEGIN

    -- Validate officer role

    BLOOD_ACCESS_RULE_PKG.ASSERT_ROLE_ACCESS(
        P_USER_ID,
        'BLOOD_BANK_OFFICER',
        'REVIEW_BLOOD_REQUEST'
    );

    V_DECISION := UPPER(TRIM(P_DECISION));

    -- Validate decision

    IF V_DECISION IS NULL
       OR V_DECISION NOT IN ('APPROVED', 'REJECTED') THEN

        RAISE_APPLICATION_ERROR(
            -20106,
            'Invalid review decision.'
        );

    END IF;

    -- Retrieve and lock request

    SELECT REQUEST_STATUS,
           REQUESTED_UNITS,
           DATA_SOURCE
    INTO V_STATUS,
         V_REQUESTED_UNITS,
         V_DATA_SOURCE
    FROM BLOOD_REQUESTS
    WHERE REQUEST_ID = P_REQUEST_ID
    FOR UPDATE;

    -- Allow simulated requests only

    IF V_DATA_SOURCE <> 'SIMULATED' THEN
        RAISE_APPLICATION_ERROR(
            -20107,
            'Only simulated requests can be reviewed.'
        );
    END IF;

    -- Prevent repeated approval or rejection

    IF V_STATUS <> 'PENDING' THEN
        RAISE_APPLICATION_ERROR(
            -20108,
            'Only pending requests can be reviewed.'
        );
    END IF;

    IF V_DECISION = 'APPROVED' THEN

        -- Validate approved quantity

        IF P_APPROVED_UNITS IS NULL
           OR P_APPROVED_UNITS <= 0
           OR P_APPROVED_UNITS > V_REQUESTED_UNITS
           OR P_APPROVED_UNITS <>
              TRUNC(P_APPROVED_UNITS) THEN

            RAISE_APPLICATION_ERROR(
                -20109,
                'Invalid approved quantity.'
            );

        END IF;

        UPDATE BLOOD_REQUESTS
        SET REQUEST_STATUS = 'APPROVED',
            APPROVED_UNITS = P_APPROVED_UNITS,
            APPROVED_BY = P_USER_ID,
            APPROVED_AT = SYSTIMESTAMP
        WHERE REQUEST_ID = P_REQUEST_ID;

    ELSE

        UPDATE BLOOD_REQUESTS
        SET REQUEST_STATUS = 'REJECTED',
            APPROVED_UNITS = 0,
            APPROVED_BY = P_USER_ID,
            APPROVED_AT = SYSTIMESTAMP
        WHERE REQUEST_ID = P_REQUEST_ID;

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20110,
            'Blood request not found.'
        );

END;
/


SET SERVEROUTPUT ON;

BEGIN

    PR_REVIEW_BLOOD_REQUEST(
        24, 1, 'APPROVED', 5
    );

    DBMS_OUTPUT.PUT_LINE(
        'FAIL: Unauthorized approval allowed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20012 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Analyst cannot approve requests.'
            );
        ELSE
            RAISE;
        END IF;
END;
/


BEGIN

    PR_REVIEW_BLOOD_REQUEST(
        22, 1, 'APPROVED', 10
    );

    DBMS_OUTPUT.PUT_LINE(
        'FAIL: Invalid quantity accepted.'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20109 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Invalid quantity blocked.'
            );
        ELSE
            RAISE;
        END IF;
END;
/

BEGIN

    PR_REVIEW_BLOOD_REQUEST(
        P_USER_ID        => 22,
        P_REQUEST_ID     => 1,
        P_DECISION       => 'APPROVED',
        P_APPROVED_UNITS => 5
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Simulated request approved.'
    );

END;
/


BEGIN

    PR_REVIEW_BLOOD_REQUEST(
        22, 1, 'APPROVED', 5
    );

    DBMS_OUTPUT.PUT_LINE(
        'FAIL: Duplicate approval allowed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20108 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Duplicate approval blocked.'
            );
        ELSE
            RAISE;
        END IF;
END;
/

SELECT REQUEST_ID,
       REQUESTED_BY,
       REQUESTED_UNITS,
       APPROVED_UNITS,
       REQUEST_STATUS,
       APPROVED_BY,
       APPROVED_AT,
       DATA_SOURCE
FROM BLOOD_REQUESTS
WHERE REQUEST_ID = 1;

SELECT NAME, TYPE, LINE, TEXT
FROM USER_ERRORS
WHERE NAME = 'PR_REVIEW_BLOOD_REQUEST'
ORDER BY LINE;

commit;




CREATE OR REPLACE TRIGGER TRG_BLOOD_REQUEST_STATUS
BEFORE UPDATE OF REQUEST_STATUS ON BLOOD_REQUESTS
FOR EACH ROW

BEGIN

    IF :OLD.REQUEST_STATUS <> :NEW.REQUEST_STATUS THEN

        IF NOT (

            (:OLD.REQUEST_STATUS = 'PENDING'
             AND :NEW.REQUEST_STATUS IN (
                 'APPROVED', 'REJECTED', 'CANCELLED'
             ))

            OR

            (:OLD.REQUEST_STATUS = 'APPROVED'
             AND :NEW.REQUEST_STATUS IN (
                 'PROCESSING', 'CANCELLED'
             ))

            OR

            (:OLD.REQUEST_STATUS = 'PROCESSING'
             AND :NEW.REQUEST_STATUS = 'FULFILLED')

        ) THEN

            RAISE_APPLICATION_ERROR(
                -20111,
                'Invalid request status transition: '
                || :OLD.REQUEST_STATUS
                || ' to '
                || :NEW.REQUEST_STATUS
            );

        END IF;

    END IF;

END;
/

SET SERVEROUTPUT ON;

BEGIN

    UPDATE BLOOD_REQUESTS
    SET REQUEST_STATUS = 'PENDING'
    WHERE REQUEST_ID = 1;

    DBMS_OUTPUT.PUT_LINE(
        'FAIL: Invalid transition allowed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20111 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Invalid transition blocked.'
            );
        ELSE
            RAISE;
        END IF;
END;
/

SAVEPOINT STATUS_TEST;

UPDATE BLOOD_REQUESTS
SET REQUEST_STATUS = 'PROCESSING'
WHERE REQUEST_ID = 1;

SELECT REQUEST_ID, REQUEST_STATUS
FROM BLOOD_REQUESTS
WHERE REQUEST_ID = 1;

ROLLBACK TO STATUS_TEST;

SELECT REQUEST_ID, REQUEST_STATUS
FROM BLOOD_REQUESTS
WHERE REQUEST_ID = 1;


SELECT TRIGGER_NAME,
       TABLE_NAME,
       STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_BLOOD_REQUEST_STATUS';

SELECT NAME, TYPE, LINE, TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_BLOOD_REQUEST_STATUS';

REATE OR REPLACE TRIGGER TRG_BLOOD_REQUEST_AUDIT
AFTER INSERT OR UPDATE OF REQUEST_STATUS
ON BLOOD_REQUESTS
FOR EACH ROW

DECLARE
    V_ACTION VARCHAR2(30);
    V_OLD_VALUE VARCHAR2(400);
    V_NEW_VALUE VARCHAR2(400);

BEGIN

    IF INSERTING THEN

        V_ACTION := 'CREATE_REQUEST';
        V_OLD_VALUE := NULL;

    ELSE

        V_ACTION := 'UPDATE_REQUEST_STATUS';

        V_OLD_VALUE :=
            'STATUS=' || :OLD.REQUEST_STATUS ||
            ';APPROVED_UNITS=' || :OLD.APPROVED_UNITS;

    END IF;

    V_NEW_VALUE :=
        'STATUS=' || :NEW.REQUEST_STATUS ||
        ';REQUESTED_UNITS=' || :NEW.REQUESTED_UNITS ||
        ';APPROVED_UNITS=' || :NEW.APPROVED_UNITS;

    INSERT INTO INVENTORY_AUDIT_LOG (
        ENTITY_TYPE,
        ENTITY_ID,
        ACTION_TYPE,
        OLD_VALUE,
        NEW_VALUE,
        PERFORMED_BY,
        EVENT_TIMESTAMP
    ) VALUES (
        'BLOOD_REQUESTS',
        :NEW.REQUEST_ID,
        V_ACTION,
        V_OLD_VALUE,
        V_NEW_VALUE,
        USER,
        SYSTIMESTAMP
    );

END;
/

SET SERVEROUTPUT ON;

DECLARE
    V_REQUEST_ID NUMBER;
BEGIN

    BLOOD_REQUEST_PKG.CREATE_REQUEST(
        P_USER_ID         => 23,
        P_FACILITY_ID     => 3971,
        P_BLOOD_GROUP     => 'A+',
        P_REQUESTED_UNITS => 3,
        P_PRIORITY_LEVEL  => 'NORMAL',
        P_REQUEST_ID      => V_REQUEST_ID
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Request created. ID = ' || V_REQUEST_ID
    );

    PR_REVIEW_BLOOD_REQUEST(
        P_USER_ID        => 22,
        P_REQUEST_ID     => V_REQUEST_ID,
        P_DECISION       => 'REJECTED',
        P_APPROVED_UNITS => 0
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Simulated request rejected.'
    );

END;
/


SELECT REQUEST_ID,
       BLOOD_GROUP,
       REQUESTED_UNITS,
       APPROVED_UNITS,
       REQUEST_STATUS,
       DATA_SOURCE
FROM BLOOD_REQUESTS
ORDER BY REQUEST_ID;

SELECT AUDIT_ID,
       ENTITY_TYPE,
       ENTITY_ID,
       ACTION_TYPE,
       OLD_VALUE,
       NEW_VALUE,
       PERFORMED_BY,
       EVENT_TIMESTAMP
FROM INVENTORY_AUDIT_LOG
WHERE ENTITY_TYPE = 'BLOOD_REQUESTS'
ORDER BY AUDIT_ID;

SELECT NAME, TYPE, LINE, TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_BLOOD_REQUEST_AUDIT';

COMMIT;