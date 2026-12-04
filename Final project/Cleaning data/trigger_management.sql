/* =========================================================
   TRIGGER: TRG_APPOINTMENT_STATUS_RULES
   PURPOSE: Validate appointment status transitions
   ========================================================= */

CREATE OR REPLACE TRIGGER TRG_APPOINTMENT_STATUS_RULES
BEFORE UPDATE OF APPOINTMENT_STATUS
ON APPOINTMENTS
FOR EACH ROW
BEGIN
    IF :OLD.APPOINTMENT_STATUS = :NEW.APPOINTMENT_STATUS THEN
        RETURN;
    END IF;

    IF :OLD.APPOINTMENT_STATUS = 'Scheduled' THEN

        IF :NEW.APPOINTMENT_STATUS NOT IN (
            'Confirmed',
            'Cancelled',
            'No-Show'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20222,
                'Scheduled appointments can only become Confirmed, Cancelled, or No-Show.'
            );
        END IF;

    ELSIF :OLD.APPOINTMENT_STATUS = 'Confirmed' THEN

        IF :NEW.APPOINTMENT_STATUS NOT IN (
            'Completed',
            'Cancelled',
            'No-Show'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20223,
                'Confirmed appointments can only become Completed, Cancelled, or No-Show.'
            );
        END IF;

    ELSIF :OLD.APPOINTMENT_STATUS IN (
        'Cancelled',
        'Completed',
        'No-Show'
    ) THEN

        RAISE_APPLICATION_ERROR(
            -20224,
            'Final appointment statuses cannot be changed.'
        );

    ELSE
        RAISE_APPLICATION_ERROR(
            -20225,
            'Invalid existing appointment status.'
        );
    END IF;
END;
/

SELECT
    APPOINTMENT_ID,
    APPOINTMENT_STATUS
FROM APPOINTMENTS
WHERE APPOINTMENT_ID = 1003;

--Testing 
BEGIN
    UPDATE APPOINTMENTS
    SET APPOINTMENT_STATUS = 'Completed'
    WHERE APPOINTMENT_ID = 1003;

    DBMS_OUTPUT.PUT_LINE(
        'SUCCESS: Confirmed -> Completed transition accepted.'
    );

    ROLLBACK;
END;
/

BEGIN
    UPDATE APPOINTMENTS
    SET APPOINTMENT_STATUS = 'Scheduled'
    WHERE APPOINTMENT_ID = 1003;

    DBMS_OUTPUT.PUT_LINE(
        'ERROR: Invalid transition was accepted!'
    );

    ROLLBACK;

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20223 THEN
            DBMS_OUTPUT.PUT_LINE(
                'SUCCESS: Invalid transition rejected by trigger.'
            );
            ROLLBACK;
        ELSE
            ROLLBACK;
            RAISE;
        END IF;
END;
/
SELECT
    APPOINTMENT_ID,
    APPOINTMENT_STATUS
FROM APPOINTMENTS
WHERE APPOINTMENT_ID = 1003;

/* =========================================================
   TRIGGER: TRG_QUEUE_COUNTER_VALID
   PURPOSE:
   1. Validate counter department.
   2. Prevent assignment to inactive counters.
   ========================================================= */

CREATE OR REPLACE TRIGGER TRG_QUEUE_COUNTER_VALID
BEFORE INSERT OR UPDATE OF COUNTER_ID, APPOINTMENT_ID
ON QUEUE_TICKETS
FOR EACH ROW
DECLARE
    v_appointment_department APPOINTMENTS.DEPARTMENT_ID%TYPE;
    v_counter_department     COUNTERS.DEPARTMENT_ID%TYPE;
    v_counter_status         COUNTERS.COUNTER_STATUS%TYPE;
BEGIN
    -- A counter is optional.
    IF :NEW.COUNTER_ID IS NOT NULL THEN

        SELECT DEPARTMENT_ID
        INTO v_appointment_department
        FROM APPOINTMENTS
        WHERE APPOINTMENT_ID = :NEW.APPOINTMENT_ID;

        SELECT DEPARTMENT_ID, COUNTER_STATUS
        INTO v_counter_department, v_counter_status
        FROM COUNTERS
        WHERE COUNTER_ID = :NEW.COUNTER_ID;

        IF v_counter_department <> v_appointment_department THEN
            RAISE_APPLICATION_ERROR(
                -20226,
                'Queue counter must belong to the appointment department.'
            );
        END IF;

        IF NVL(UPPER(v_counter_status), 'INACTIVE') <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20227,
                'Cannot assign an inactive counter to a queue ticket.'
            );
        END IF;

    END IF;
END;
/

SELECT
    C.COUNTER_ID,
    C.COUNTER_NAME,
    C.DEPARTMENT_ID,
    C.COUNTER_STATUS
FROM COUNTERS C
ORDER BY C.DEPARTMENT_ID, C.COUNTER_ID;

SELECT
    QUEUE_ID,
    APPOINTMENT_ID,
    COUNTER_ID,
    QUEUE_STATUS
FROM QUEUE_TICKETS
WHERE QUEUE_ID = 49922;

---Testing 
BEGIN
    UPDATE QUEUE_TICKETS
    SET COUNTER_ID = 5
    WHERE QUEUE_ID = 49922;

    DBMS_OUTPUT.PUT_LINE(
        'SUCCESS: Counter 5 accepted for Cardiology.'
    );

    ROLLBACK;
END;
/

BEGIN
    UPDATE QUEUE_TICKETS
    SET COUNTER_ID = 3
    WHERE QUEUE_ID = 49922;

    DBMS_OUTPUT.PUT_LINE(
        'ERROR: Invalid counter assignment was accepted!'
    );

    ROLLBACK;

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20226 THEN
            DBMS_OUTPUT.PUT_LINE(
                'SUCCESS: Counter from another department rejected.'
            );
            ROLLBACK;
        ELSE
            ROLLBACK;
            RAISE;
        END IF;
END;
/
BEGIN
    UPDATE COUNTERS
    SET COUNTER_STATUS = 'INACTIVE'
    WHERE COUNTER_ID = 5;

    UPDATE QUEUE_TICKETS
    SET COUNTER_ID = 5
    WHERE QUEUE_ID = 49922;

    DBMS_OUTPUT.PUT_LINE(
        'ERROR: Inactive counter was accepted!'
    );

    ROLLBACK;

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20227 THEN
            DBMS_OUTPUT.PUT_LINE(
                'SUCCESS: Inactive counter assignment rejected.'
            );
            ROLLBACK;
        ELSE
            ROLLBACK;
            RAISE;
        END IF;
END;
/

SELECT
    Q.QUEUE_ID,
    Q.APPOINTMENT_ID,
    Q.COUNTER_ID,
    Q.QUEUE_STATUS,
    C.COUNTER_STATUS
FROM QUEUE_TICKETS Q
JOIN COUNTERS C
    ON Q.COUNTER_ID = C.COUNTER_ID
WHERE Q.QUEUE_ID = 49922;

/* =========================================================
   TRIGGER: TRG_SERVICE_DEACTIVATION_PROTECT
   PURPOSE:
   Prevent service deactivation when scheduled or
   confirmed appointments still use that service.
   ========================================================= */

CREATE OR REPLACE TRIGGER TRG_SERVICE_DEACTIVATION_PROTECT
BEFORE UPDATE OF SERVICE_STATUS
ON SERVICES
FOR EACH ROW
DECLARE
    v_active_appointments NUMBER;
BEGIN
    IF NVL(UPPER(:NEW.SERVICE_STATUS), 'INACTIVE') <> 'ACTIVE'
       AND UPPER(NVL(:OLD.SERVICE_STATUS, 'INACTIVE')) = 'ACTIVE'
    THEN

        SELECT COUNT(*)
        INTO v_active_appointments
        FROM APPOINTMENTS
        WHERE SERVICE_ID = :OLD.SERVICE_ID
          AND APPOINTMENT_STATUS IN (
              'Scheduled',
              'Confirmed'
          );

        IF v_active_appointments > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20228,
                'Cannot deactivate service while scheduled or confirmed appointments use it.'
            );
        END IF;

    END IF;
END;
/

UPDATE SERVICES
SET SERVICE_STATUS = 'INACTIVE'
WHERE SERVICE_ID = 6;

UPDATE SERVICES
SET SERVICE_STATUS = 'INACTIVE'
WHERE SERVICE_ID = 21;
ROLLBACK;

SELECT SERVICE_ID, SERVICE_NAME, SERVICE_STATUS
FROM SERVICES
WHERE SERVICE_ID IN (6, 21);

SELECT APPOINTMENT_ID, APPOINTMENT_STATUS
FROM APPOINTMENTS
WHERE APPOINTMENT_ID = 1003;