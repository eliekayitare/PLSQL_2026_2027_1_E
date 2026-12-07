CREATE OR REPLACE PACKAGE APPOINTMENT_PKG AS

    PROCEDURE CREATE_APPOINTMENT(
        P_PATIENT_ID       IN NUMBER,
        P_DOCTOR_ID        IN NUMBER,
        P_RECEPTIONIST_ID  IN NUMBER,
        P_DEPARTMENT_ID    IN NUMBER,
        P_APPOINTMENT_DATE IN TIMESTAMP,
        P_SERVICE_ID       IN NUMBER,
        P_APPOINTMENT_ID   OUT NUMBER
    );

    PROCEDURE CONFIRM_APPOINTMENT(
        P_APPOINTMENT_ID  IN NUMBER,
        P_RECEPTIONIST_ID IN NUMBER
    );

    PROCEDURE CANCEL_APPOINTMENT(
        P_APPOINTMENT_ID  IN NUMBER,
        P_RECEPTIONIST_ID IN NUMBER
    );

END APPOINTMENT_PKG;
/

CREATE OR REPLACE PACKAGE BODY APPOINTMENT_PKG AS

    PROCEDURE CREATE_APPOINTMENT(
        P_PATIENT_ID       IN NUMBER,
        P_DOCTOR_ID        IN NUMBER,
        P_RECEPTIONIST_ID  IN NUMBER,
        P_DEPARTMENT_ID    IN NUMBER,
        P_APPOINTMENT_DATE IN TIMESTAMP,
        P_SERVICE_ID       IN NUMBER,
        P_APPOINTMENT_ID   OUT NUMBER
    )
    IS
        V_COUNT NUMBER;
    BEGIN
        -- 1. Verify receptionist authorization
        DQMS_AUTH_PKG.ASSERT_ROLE(P_RECEPTIONIST_ID, 2);

        -- 2. Validate patient
        SELECT COUNT(*)
        INTO V_COUNT
        FROM PATIENTS
        WHERE PATIENT_ID = P_PATIENT_ID;

        IF V_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20301,
                'Patient does not exist.'
            );
        END IF;

        -- 3. Validate selected doctor
        SELECT COUNT(*)
        INTO V_COUNT
        FROM STAFF
        WHERE STAFF_ID = P_DOCTOR_ID
          AND JOB_TITLE = 'Doctor'
          AND EMPLOYMENT_STATUS = 'Active'
          AND DEPARTMENT_ID = P_DEPARTMENT_ID;

        IF V_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20302,
                'Selected doctor is inactive or does not belong to this department.'
            );
        END IF;

        -- 4. Validate department
        SELECT COUNT(*)
        INTO V_COUNT
        FROM DEPARTMENTS
        WHERE DEPARTMENT_ID = P_DEPARTMENT_ID;

        IF V_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20303,
                'Selected department does not exist.'
            );
        END IF;

        -- 5. Validate service, when supplied
        IF P_SERVICE_ID IS NOT NULL THEN

            SELECT COUNT(*)
            INTO V_COUNT
            FROM SERVICES
            WHERE SERVICE_ID = P_SERVICE_ID
              AND DEPARTMENT_ID = P_DEPARTMENT_ID
              AND SERVICE_STATUS = 'ACTIVE';

            IF V_COUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20304,
                    'Selected service is inactive or does not belong to this department.'
                );
            END IF;

        END IF;

        -- 6. Validate appointment date
        IF P_APPOINTMENT_DATE IS NULL
           OR P_APPOINTMENT_DATE <= SYSTIMESTAMP THEN

            RAISE_APPLICATION_ERROR(
                -20305,
                'Appointment date must be in the future.'
            );

        END IF;

        -- 7. Generate appointment ID
        P_APPOINTMENT_ID := APPOINTMENT_SEQ.NEXTVAL;

        -- 8. Insert appointment
        INSERT INTO APPOINTMENTS (
            APPOINTMENT_ID,
            PATIENT_ID,
            STAFF_ID,
            DEPARTMENT_ID,
            APPOINTMENT_DATE,
            APPOINTMENT_STATUS,
            SERVICE_ID
        )
        VALUES (
            P_APPOINTMENT_ID,
            P_PATIENT_ID,
            P_DOCTOR_ID,
            P_DEPARTMENT_ID,
            P_APPOINTMENT_DATE,
            'Scheduled',
            P_SERVICE_ID
        );

    
    END CREATE_APPOINTMENT;


    PROCEDURE CONFIRM_APPOINTMENT(
        P_APPOINTMENT_ID  IN NUMBER,
        P_RECEPTIONIST_ID IN NUMBER
    )
    IS
        V_STATUS APPOINTMENTS.APPOINTMENT_STATUS%TYPE;
    BEGIN
        -- 1. Verify receptionist authorization
        DQMS_AUTH_PKG.ASSERT_ROLE(P_RECEPTIONIST_ID, 2);

        -- 2. Find and lock the appointment
        BEGIN
            SELECT APPOINTMENT_STATUS
            INTO V_STATUS
            FROM APPOINTMENTS
            WHERE APPOINTMENT_ID = P_APPOINTMENT_ID
            FOR UPDATE;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20306,
                    'Appointment does not exist.'
                );
        END;

        -- 3. Only Scheduled appointments can be confirmed
        IF V_STATUS <> 'Scheduled' THEN
            RAISE_APPLICATION_ERROR(
                -20307,
                'Only scheduled appointments can be confirmed.'
            );
        END IF;

        -- 4. Update appointment status
        UPDATE APPOINTMENTS
        SET APPOINTMENT_STATUS = 'Confirmed'
        WHERE APPOINTMENT_ID = P_APPOINTMENT_ID;

    END CONFIRM_APPOINTMENT;
    
        PROCEDURE CANCEL_APPOINTMENT(
        P_APPOINTMENT_ID  IN NUMBER,
        P_RECEPTIONIST_ID IN NUMBER
    )
    IS
        V_STATUS APPOINTMENTS.APPOINTMENT_STATUS%TYPE;
    BEGIN
        -- 1. Verify receptionist authorization
        DQMS_AUTH_PKG.ASSERT_ROLE(P_RECEPTIONIST_ID, 2);

        -- 2. Find and lock appointment
        BEGIN
            SELECT APPOINTMENT_STATUS
            INTO V_STATUS
            FROM APPOINTMENTS
            WHERE APPOINTMENT_ID = P_APPOINTMENT_ID
            FOR UPDATE;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20308,
                    'Appointment does not exist.'
                );
        END;

        -- 3. Validate appointment status
        IF V_STATUS NOT IN ('Scheduled', 'Confirmed') THEN
            RAISE_APPLICATION_ERROR(
                -20309,
                'Only scheduled or confirmed appointments can be cancelled.'
            );
        END IF;

        -- 4. Cancel appointment
        UPDATE APPOINTMENTS
        SET APPOINTMENT_STATUS = 'Cancelled'
        WHERE APPOINTMENT_ID = P_APPOINTMENT_ID;

    END CANCEL_APPOINTMENT;

END APPOINTMENT_PKG;
/


SET SERVEROUTPUT ON;

DECLARE
    V_APPOINTMENT_ID NUMBER;
BEGIN
    APPOINTMENT_PKG.CREATE_APPOINTMENT(
        P_PATIENT_ID       => 3,
        P_DOCTOR_ID        => 103,
        P_RECEPTIONIST_ID  => 106,
        P_DEPARTMENT_ID    => 3,
        P_APPOINTMENT_DATE => SYSTIMESTAMP + INTERVAL '2' DAY,
        P_SERVICE_ID       => 6,
        P_APPOINTMENT_ID   => V_APPOINTMENT_ID
    );
    
    

    DBMS_OUTPUT.PUT_LINE(
        'Appointment created successfully. ID: ' || V_APPOINTMENT_ID
    );

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/