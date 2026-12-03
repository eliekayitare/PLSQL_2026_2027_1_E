
-- ============================================================
-- PROJECT: Rwanda Elderly Care and Benefits Management System
-- REQUIREMENT 3: BUSINESS RULES IN PL/SQL
-- STUDENT: Umwali Keza Kenia
-- STUDENT ID: 29079

-- ============================================================


-- ============================================================
-- PACKAGE SPECIFICATION
-- Contains public procedure declarations.
-- ============================================================

CREATE OR REPLACE PACKAGE RECBMS_BUSINESS_PKG AS

    -- RULE 1: BENEFICIARY REGISTRATION
    PROCEDURE REGISTER_BENEFICIARY(
        P_USER_ID IN NUMBER,
        P_NATIONAL_ID IN VARCHAR2,
        P_FIRST_NAME IN VARCHAR2,
        P_LAST_NAME IN VARCHAR2,
        P_DATE_OF_BIRTH IN DATE,
        P_GENDER IN VARCHAR2,
        P_PHONE_NUMBER IN VARCHAR2,
        P_PROVINCE IN VARCHAR2,
        P_DISTRICT IN VARCHAR2,
        P_SECTOR IN VARCHAR2 DEFAULT NULL,
        P_CELL_NAME IN VARCHAR2 DEFAULT NULL,
        P_VILLAGE IN VARCHAR2 DEFAULT NULL,
        P_BENEFICIARY_ID OUT NUMBER
    );

    -- RULE 2: BENEFIT TYPE CREATION
    PROCEDURE CREATE_BENEFIT_TYPE(
        P_BENEFIT_NAME IN VARCHAR2,
        P_BENEFIT_CATEGORY IN VARCHAR2,
        P_DESCRIPTION IN VARCHAR2,
        P_BENEFIT_TYPE_ID OUT NUMBER
    );

    -- RULE 3: BENEFIT APPLICATION SUBMISSION
    PROCEDURE SUBMIT_BENEFIT_APPLICATION(
        P_BENEFICIARY_ID IN NUMBER,
        P_BENEFIT_TYPE_ID IN NUMBER,
        P_AMOUNT_REQUESTED IN NUMBER,
        P_APPLICATION_REASON IN VARCHAR2,
        P_APPLICATION_ID OUT NUMBER
    );

    -- RULE 4: APPROVE OR REJECT BENEFIT APPLICATION
    PROCEDURE DECIDE_BENEFIT_APPLICATION(
        P_APPLICATION_ID IN NUMBER,
        P_DECISION IN VARCHAR2,
        P_DECISION_REASON IN VARCHAR2
    );

    -- RULE 5: PROCESS BENEFIT PAYMENTS
    PROCEDURE PROCESS_BENEFIT_PAYMENT(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PAYMENT_AMOUNT IN NUMBER,
        P_PAYMENT_METHOD IN VARCHAR2,
        P_PAYMENT_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_PAYMENT_ID OUT NUMBER
    );

    -- RULE 6: RECORD FOOD BENEFIT USAGE
    PROCEDURE RECORD_FOOD_BENEFIT_USAGE(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PROVIDER_ID IN NUMBER,
        P_RECORDED_BY IN NUMBER,
        P_BENEFIT_DESCRIPTION IN VARCHAR2,
        P_DISCOUNT_AMOUNT IN NUMBER,
        P_USAGE_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_NOTES IN VARCHAR2,
        P_USAGE_ID OUT NUMBER
    );

    -- RULE 7: RECORD HEALTHCARE ASSISTANCE
    PROCEDURE RECORD_HEALTHCARE_ASSISTANCE(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PROVIDER_ID IN NUMBER,
        P_HANDLED_BY IN NUMBER,
        P_ASSISTANCE_DATE IN DATE,
        P_ASSISTANCE_TYPE IN VARCHAR2,
        P_SERVICE_DESCRIPTION IN VARCHAR2,
        P_ASSISTANCE_STATUS IN VARCHAR2,
        P_NOTES IN VARCHAR2,
        P_ASSISTANCE_ID OUT NUMBER
    );

    -- RULE 8: RECORD BENEFICIARY FOLLOW-UP
    PROCEDURE RECORD_BENEFICIARY_FOLLOWUP(
        P_BENEFICIARY_ID IN NUMBER,
        P_SOCIAL_WORKER_ID IN NUMBER,
        P_FOLLOWUP_DATE IN DATE,
        P_FOLLOWUP_TYPE IN VARCHAR2,
        P_OBSERVATIONS IN VARCHAR2,
        P_SUPPORT_PROVIDED IN VARCHAR2,
        P_NEXT_FOLLOWUP_DATE IN DATE,
        P_FOLLOWUP_STATUS IN VARCHAR2,
        P_FOLLOWUP_ID OUT NUMBER
    );

END RECBMS_BUSINESS_PKG;
/

SHOW ERRORS PACKAGE RECBMS_BUSINESS_PKG;


-- ============================================================
-- PACKAGE BODY
-- Contains the actual implementation of all business rules.
-- ============================================================

CREATE OR REPLACE PACKAGE BODY RECBMS_BUSINESS_PKG AS


    -- ========================================================
    -- PRIVATE VALIDATION PROCEDURE
    -- Purpose: Check that required text values are supplied.
    -- Used by Rules 1 and 2.
    -- ========================================================

    PROCEDURE VALIDATE_REQUIRED_TEXT(
        P_VALUE IN VARCHAR2,
        P_FIELD_NAME IN VARCHAR2
    ) IS
    BEGIN
        IF P_VALUE IS NULL OR TRIM(P_VALUE) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20201,
                P_FIELD_NAME || ' is required.'
            );
        END IF;
    END VALIDATE_REQUIRED_TEXT;


    -- ========================================================
    -- PRIVATE VALIDATION PROCEDURE
    -- Purpose: Ensure beneficiary is at least 60 years old.
    -- Used by Rules 1 and 3.
    -- ========================================================

    PROCEDURE VALIDATE_ELDERLY_AGE(
        P_DATE_OF_BIRTH IN DATE
    ) IS
        V_AGE NUMBER;
    BEGIN
        IF P_DATE_OF_BIRTH IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20202,
                'Date of birth is required.'
            );
        END IF;

        IF P_DATE_OF_BIRTH > SYSDATE THEN
            RAISE_APPLICATION_ERROR(
                -20203,
                'Date of birth cannot be in the future.'
            );
        END IF;

        V_AGE := TRUNC(
            MONTHS_BETWEEN(
                TRUNC(SYSDATE),
                TRUNC(P_DATE_OF_BIRTH)
            ) / 12
        );

        IF V_AGE < 60 THEN
            RAISE_APPLICATION_ERROR(
                -20204,
                'Beneficiary is not eligible. Minimum required age is 60.'
            );
        END IF;
    END VALIDATE_ELDERLY_AGE;


    -- ========================================================
    -- RULE 1: BENEFICIARY REGISTRATION
    --
    -- Business rules:
    -- 1. First name, last name, gender, province and district
    --    are required.
    -- 2. Date of birth is required.
    -- 3. Beneficiary must be at least 60 years old.
    -- 4. Future dates of birth are not allowed.
    -- 5. Gender must be MALE, FEMALE or OTHER.
    -- 6. National ID cannot exceed 20 characters.
    -- 7. Supplied user account must exist and cannot already
    --    be linked to another beneficiary.
    -- 8. Newly registered beneficiaries are ACTIVE.
    --
    -- PUBLIC: Register an eligible older person.
    -- ========================================================

    PROCEDURE REGISTER_BENEFICIARY(
        P_USER_ID IN NUMBER,
        P_NATIONAL_ID IN VARCHAR2,
        P_FIRST_NAME IN VARCHAR2,
        P_LAST_NAME IN VARCHAR2,
        P_DATE_OF_BIRTH IN DATE,
        P_GENDER IN VARCHAR2,
        P_PHONE_NUMBER IN VARCHAR2,
        P_PROVINCE IN VARCHAR2,
        P_DISTRICT IN VARCHAR2,
        P_SECTOR IN VARCHAR2 DEFAULT NULL,
        P_CELL_NAME IN VARCHAR2 DEFAULT NULL,
        P_VILLAGE IN VARCHAR2 DEFAULT NULL,
        P_BENEFICIARY_ID OUT NUMBER
    ) IS
        V_USER_COUNT NUMBER;
        V_BENEFICIARY_COUNT NUMBER;
        V_GENDER VARCHAR2(10);
    BEGIN
        VALIDATE_REQUIRED_TEXT(P_FIRST_NAME, 'First name');
        VALIDATE_REQUIRED_TEXT(P_LAST_NAME, 'Last name');
        VALIDATE_REQUIRED_TEXT(P_GENDER, 'Gender');
        VALIDATE_REQUIRED_TEXT(P_PROVINCE, 'Province');
        VALIDATE_REQUIRED_TEXT(P_DISTRICT, 'District');

        VALIDATE_ELDERLY_AGE(P_DATE_OF_BIRTH);

        V_GENDER := UPPER(TRIM(P_GENDER));

        IF V_GENDER NOT IN ('MALE', 'FEMALE', 'OTHER') THEN
            RAISE_APPLICATION_ERROR(
                -20206,
                'Invalid gender. Use MALE, FEMALE or OTHER.'
            );
        END IF;

        IF P_NATIONAL_ID IS NOT NULL
           AND LENGTH(TRIM(P_NATIONAL_ID)) > 20 THEN
            RAISE_APPLICATION_ERROR(
                -20207,
                'National ID cannot exceed 20 characters.'
            );
        END IF;

        -- A login account is optional.
        IF P_USER_ID IS NOT NULL THEN

            SELECT COUNT(*)
            INTO V_USER_COUNT
            FROM SYSTEM_USERS
            WHERE USER_ID = P_USER_ID;

            IF V_USER_COUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20208,
                    'The supplied user account does not exist.'
                );
            END IF;

            SELECT COUNT(*)
            INTO V_BENEFICIARY_COUNT
            FROM BENEFICIARIES
            WHERE USER_ID = P_USER_ID;

            IF V_BENEFICIARY_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20209,
                    'This user account is already linked to a beneficiary.'
                );
            END IF;

        END IF;

        INSERT INTO BENEFICIARIES (
            USER_ID,
            NATIONAL_ID,
            FIRST_NAME,
            LAST_NAME,
            DATE_OF_BIRTH,
            GENDER,
            PHONE_NUMBER,
            PROVINCE,
            DISTRICT,
            SECTOR,
            CELL_NAME,
            VILLAGE,
            REGISTRATION_DATE,
            BENEFICIARY_STATUS
        )
        VALUES (
            P_USER_ID,
            TRIM(P_NATIONAL_ID),
            INITCAP(TRIM(P_FIRST_NAME)),
            INITCAP(TRIM(P_LAST_NAME)),
            P_DATE_OF_BIRTH,
            V_GENDER,
            TRIM(P_PHONE_NUMBER),
            INITCAP(TRIM(P_PROVINCE)),
            INITCAP(TRIM(P_DISTRICT)),
            INITCAP(TRIM(P_SECTOR)),
            INITCAP(TRIM(P_CELL_NAME)),
            INITCAP(TRIM(P_VILLAGE)),
            SYSDATE,
            'ACTIVE'
        )
        RETURNING BENEFICIARY_ID INTO P_BENEFICIARY_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Beneficiary registered successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'BENEFICIARY ID: ' || P_BENEFICIARY_ID
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20210,
                'Registration failed. National ID or another unique value is already registered.'
            );
    END REGISTER_BENEFICIARY;


    -- ========================================================
    -- RULE 2: BENEFIT TYPE CREATION
    --
    -- Business rules:
    -- R2.1: Benefit name is required.
    -- R2.2: Benefit category is required.
    -- R2.3: Only FINANCIAL, FOOD and HEALTHCARE are permitted.
    -- R2.4: Duplicate benefit names are not allowed.
    -- R2.5: Every newly created benefit type is active by default.
    --
    -- PUBLIC: Create a benefit type in an approved category.
    -- ========================================================

    PROCEDURE CREATE_BENEFIT_TYPE(
        P_BENEFIT_NAME IN VARCHAR2,
        P_BENEFIT_CATEGORY IN VARCHAR2,
        P_DESCRIPTION IN VARCHAR2,
        P_BENEFIT_TYPE_ID OUT NUMBER
    ) IS
        V_CATEGORY VARCHAR2(30);
    BEGIN
        -- R2.1 and R2.2: Check required values.
        VALIDATE_REQUIRED_TEXT(
            P_BENEFIT_NAME,
            'Benefit name'
        );

        VALIDATE_REQUIRED_TEXT(
            P_BENEFIT_CATEGORY,
            'Benefit category'
        );

        V_CATEGORY := UPPER(TRIM(P_BENEFIT_CATEGORY));

        -- R2.3: Allow only the three approved categories.
        IF V_CATEGORY NOT IN (
            'FINANCIAL',
            'FOOD',
            'HEALTHCARE'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20211,
                'Invalid category. Use FINANCIAL, FOOD or HEALTHCARE.'
            );
        END IF;

        -- R2.5: New benefit types are active by default.
        INSERT INTO BENEFIT_TYPES (
            BENEFIT_NAME,
            BENEFIT_CATEGORY,
            DESCRIPTION,
            IS_ACTIVE,
            CREATED_AT
        )
        VALUES (
            INITCAP(TRIM(P_BENEFIT_NAME)),
            V_CATEGORY,
            TRIM(P_DESCRIPTION),
            'Y',
            SYSTIMESTAMP
        )
        RETURNING BENEFIT_TYPE_ID INTO P_BENEFIT_TYPE_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Benefit type created successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'BENEFIT TYPE ID: ' || P_BENEFIT_TYPE_ID
        );

    EXCEPTION
        -- R2.4: Prevent duplicate benefit names.
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20212,
                'This benefit name already exists.'
            );
    END CREATE_BENEFIT_TYPE;


    -- ========================================================
    -- RULE 3: BENEFIT APPLICATION SUBMISSION
    --
    -- Business rules:
    -- R3.1: Beneficiary must exist.
    -- R3.2: Beneficiary must have ACTIVE status.
    -- R3.3: Beneficiary must be at least 60 years old.
    -- R3.4: Benefit type must exist.
    -- R3.5: Benefit type must be active (IS_ACTIVE = Y).
    -- R3.6: Requested amount cannot be negative.
    -- R3.7: New applications must have PENDING status.
    --
    -- PUBLIC: Submit a benefit application.
    -- ========================================================

    PROCEDURE SUBMIT_BENEFIT_APPLICATION(
        P_BENEFICIARY_ID IN NUMBER,
        P_BENEFIT_TYPE_ID IN NUMBER,
        P_AMOUNT_REQUESTED IN NUMBER,
        P_APPLICATION_REASON IN VARCHAR2,
        P_APPLICATION_ID OUT NUMBER
    ) IS
        V_DATE_OF_BIRTH BENEFICIARIES.DATE_OF_BIRTH%TYPE;
        V_BENEFICIARY_STATUS BENEFICIARIES.BENEFICIARY_STATUS%TYPE;
        V_BENEFIT_ACTIVE BENEFIT_TYPES.IS_ACTIVE%TYPE;
    BEGIN

        -- R3.1: Check that the beneficiary exists.
        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20213,
                'Beneficiary ID is required.'
            );
        END IF;

        BEGIN
            SELECT DATE_OF_BIRTH, BENEFICIARY_STATUS
            INTO V_DATE_OF_BIRTH, V_BENEFICIARY_STATUS
            FROM BENEFICIARIES
            WHERE BENEFICIARY_ID = P_BENEFICIARY_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20214,
                    'Beneficiary does not exist.'
                );
        END;

        -- R3.2: Only active beneficiaries may apply.
        IF UPPER(TRIM(V_BENEFICIARY_STATUS)) <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20215,
                'Application rejected. Beneficiary is not active.'
            );
        END IF;

        -- R3.3: Check the minimum age of 60.
        VALIDATE_ELDERLY_AGE(V_DATE_OF_BIRTH);

        -- R3.4: Check that the benefit type exists.
        IF P_BENEFIT_TYPE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20216,
                'Benefit type ID is required.'
            );
        END IF;

        BEGIN
            SELECT IS_ACTIVE
            INTO V_BENEFIT_ACTIVE
            FROM BENEFIT_TYPES
            WHERE BENEFIT_TYPE_ID = P_BENEFIT_TYPE_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20217,
                    'The requested benefit type does not exist.'
                );
        END;

        -- R3.5: Benefit type must be active.
        IF UPPER(TRIM(V_BENEFIT_ACTIVE)) <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                -20218,
                'Application rejected. This benefit type is inactive.'
            );
        END IF;

        -- R3.6: Requested amount must not be negative.
        IF P_AMOUNT_REQUESTED < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20219,
                'Requested amount cannot be negative.'
            );
        END IF;

        -- R3.7: Save the new application with PENDING status.
        -- APPLICATION_DATE is supplied automatically by its default.
        INSERT INTO BENEFIT_APPLICATIONS (
            BENEFICIARY_ID,
            BENEFIT_TYPE_ID,
            APPLICATION_STATUS,
            AMOUNT_REQUESTED,
            APPLICATION_REASON
        )
        VALUES (
            P_BENEFICIARY_ID,
            P_BENEFIT_TYPE_ID,
            'PENDING',
            P_AMOUNT_REQUESTED,
            TRIM(P_APPLICATION_REASON)
        )
        RETURNING APPLICATION_ID INTO P_APPLICATION_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Benefit application submitted successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'APPLICATION ID: ' || P_APPLICATION_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'APPLICATION STATUS: PENDING'
        );

    END SUBMIT_BENEFIT_APPLICATION;
    -- ========================================================
    -- RULE 4: APPROVE OR REJECT BENEFIT APPLICATION
    -- Business rules:
    -- R4.1: Application must exist.
    -- R4.2: Only PENDING applications can be decided.
    -- R4.3: Decision must be APPROVED or REJECTED.
    -- R4.4: Decision reason is required.
    -- R4.5: Decision date must be recorded.
    -- ========================================================

    PROCEDURE DECIDE_BENEFIT_APPLICATION(
        P_APPLICATION_ID IN NUMBER,
        P_DECISION IN VARCHAR2,
        P_DECISION_REASON IN VARCHAR2
    ) IS
        V_CURRENT_STATUS BENEFIT_APPLICATIONS.APPLICATION_STATUS%TYPE;
        V_DECISION VARCHAR2(20);
    BEGIN
        -- R4.1: Validate application ID and confirm application exists.
        IF P_APPLICATION_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20220,
                'Application ID is required.'
            );
        END IF;

        BEGIN
            SELECT APPLICATION_STATUS
            INTO V_CURRENT_STATUS
            FROM BENEFIT_APPLICATIONS
            WHERE APPLICATION_ID = P_APPLICATION_ID;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20221,
                    'Benefit application does not exist.'
                );
        END;

        -- R4.2: Only pending applications can receive a decision.
        IF UPPER(TRIM(V_CURRENT_STATUS)) <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                -20222,
                'Only pending applications can be approved or rejected.'
            );
        END IF;

        -- R4.3: Validate the decision.
        V_DECISION := UPPER(TRIM(P_DECISION));

        IF V_DECISION NOT IN ('APPROVED', 'REJECTED') THEN
            RAISE_APPLICATION_ERROR(
                -20223,
                'Invalid decision. Use APPROVED or REJECTED.'
            );
        END IF;

        -- R4.4: A decision reason must be provided.
        VALIDATE_REQUIRED_TEXT(
            P_DECISION_REASON,
            'Decision reason'
        );

        -- R4.5: Save decision, decision date and reason.
        UPDATE BENEFIT_APPLICATIONS
        SET APPLICATION_STATUS = V_DECISION,
            DECISION_DATE = SYSDATE,
            DECISION_REASON = TRIM(P_DECISION_REASON)
        WHERE APPLICATION_ID = P_APPLICATION_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Benefit application decision recorded.'
        );
        DBMS_OUTPUT.PUT_LINE(
            'APPLICATION ID: ' || P_APPLICATION_ID
        );
        DBMS_OUTPUT.PUT_LINE(
            'DECISION: ' || V_DECISION
        );
        DBMS_OUTPUT.PUT_LINE(
            'DECISION DATE: ' || TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS')
        );

    END DECIDE_BENEFIT_APPLICATION;

    -- ========================================================
    -- RULE 5: PROCESS BENEFIT PAYMENTS
    -- ========================================================

    PROCEDURE PROCESS_BENEFIT_PAYMENT(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PAYMENT_AMOUNT IN NUMBER,
        P_PAYMENT_METHOD IN VARCHAR2,
        P_PAYMENT_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_PAYMENT_ID OUT NUMBER
    )
    IS
        V_APPLICATION_STATUS BENEFIT_APPLICATIONS.APPLICATION_STATUS%TYPE;
        V_APPLICATION_BENEFICIARY BENEFIT_APPLICATIONS.BENEFICIARY_ID%TYPE;
        V_AMOUNT_REQUESTED BENEFIT_APPLICATIONS.AMOUNT_REQUESTED%TYPE;
        V_TOTAL_COMPLETED NUMBER := 0;
        V_COUNT NUMBER;
        V_PAYMENT_METHOD VARCHAR2(30);
        V_PAYMENT_STATUS VARCHAR2(30);
    BEGIN
        -- R5.1: Application ID is required.
        IF P_APPLICATION_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(-20224, 'Application ID is required for payment.');
        END IF;

        -- R5.2: Beneficiary ID is required.
        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(-20225, 'Beneficiary ID is required for payment.');
        END IF;

        -- R5.3: Payment amount is required and must be positive.
        IF P_PAYMENT_AMOUNT IS NULL OR P_PAYMENT_AMOUNT <= 0 THEN
            RAISE_APPLICATION_ERROR(-20226, 'Payment amount must be greater than zero.');
        END IF;

        -- R5.4: Check that the application exists.
        BEGIN
            SELECT APPLICATION_STATUS, BENEFICIARY_ID, AMOUNT_REQUESTED
            INTO V_APPLICATION_STATUS, V_APPLICATION_BENEFICIARY, V_AMOUNT_REQUESTED
            FROM BENEFIT_APPLICATIONS
            WHERE APPLICATION_ID = P_APPLICATION_ID;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20227, 'Benefit application does not exist.');
        END;

        -- R5.5: Only approved applications can receive payments.
        IF V_APPLICATION_STATUS <> 'APPROVED' THEN
            RAISE_APPLICATION_ERROR(-20228, 'Only approved applications can receive payments.');
        END IF;

        -- R5.6: Payment must belong to the application beneficiary.
        IF P_BENEFICIARY_ID <> V_APPLICATION_BENEFICIARY THEN
            RAISE_APPLICATION_ERROR(-20229, 'Beneficiary does not match the application.');
        END IF;

        -- R5.7: Payment method must be valid.
        V_PAYMENT_METHOD := UPPER(TRIM(P_PAYMENT_METHOD));

        IF V_PAYMENT_METHOD IS NULL
           OR V_PAYMENT_METHOD NOT IN ('BANK_TRANSFER', 'MOBILE_MONEY', 'CASH') THEN
            RAISE_APPLICATION_ERROR(-20230, 'Invalid payment method.');
        END IF;

        -- R5.8: Payment status must be valid.
        V_PAYMENT_STATUS := UPPER(TRIM(P_PAYMENT_STATUS));

        IF V_PAYMENT_STATUS IS NULL
           OR V_PAYMENT_STATUS NOT IN ('PENDING', 'COMPLETED', 'FAILED', 'CANCELLED') THEN
            RAISE_APPLICATION_ERROR(-20231, 'Invalid payment status.');
        END IF;

        -- R5.9: Transaction reference must be unique when supplied.
        IF P_TRANSACTION_REFERENCE IS NOT NULL THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM BENEFIT_PAYMENTS
            WHERE TRANSACTION_REFERENCE = TRIM(P_TRANSACTION_REFERENCE);

            IF V_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(-20232, 'Transaction reference already exists.');
            END IF;
        END IF;

        -- R5.10: Completed payments cannot exceed the requested amount.
        IF V_AMOUNT_REQUESTED IS NOT NULL THEN
            SELECT NVL(SUM(PAYMENT_AMOUNT), 0)
            INTO V_TOTAL_COMPLETED
            FROM BENEFIT_PAYMENTS
            WHERE APPLICATION_ID = P_APPLICATION_ID
              AND PAYMENT_STATUS = 'COMPLETED';

            IF V_PAYMENT_STATUS = 'COMPLETED'
               AND V_TOTAL_COMPLETED + P_PAYMENT_AMOUNT > V_AMOUNT_REQUESTED THEN
                RAISE_APPLICATION_ERROR(-20233, 'Completed payments cannot exceed the requested amount.');
            END IF;
        END IF;

        -- R5.11: Record the payment.
        INSERT INTO BENEFIT_PAYMENTS (
            APPLICATION_ID,
            BENEFICIARY_ID,
            PAYMENT_AMOUNT,
            PAYMENT_DATE,
            PAYMENT_METHOD,
            PAYMENT_STATUS,
            TRANSACTION_REFERENCE,
            RECORDED_AT
        )
        VALUES (
            P_APPLICATION_ID,
            P_BENEFICIARY_ID,
            P_PAYMENT_AMOUNT,
            SYSDATE,
            V_PAYMENT_METHOD,
            V_PAYMENT_STATUS,
            TRIM(P_TRANSACTION_REFERENCE),
            SYSTIMESTAMP
        )
        RETURNING PAYMENT_ID INTO P_PAYMENT_ID;

        DBMS_OUTPUT.PUT_LINE('SUCCESS: Benefit payment recorded.');
        DBMS_OUTPUT.PUT_LINE('PAYMENT ID: ' || P_PAYMENT_ID);
        DBMS_OUTPUT.PUT_LINE('APPLICATION ID: ' || P_APPLICATION_ID);
        DBMS_OUTPUT.PUT_LINE('PAYMENT AMOUNT: ' || P_PAYMENT_AMOUNT || ' RWF');
        DBMS_OUTPUT.PUT_LINE('PAYMENT STATUS: ' || V_PAYMENT_STATUS);

    END PROCESS_BENEFIT_PAYMENT;


    -- ========================================================
    -- RULE 6: RECORD FOOD BENEFIT USAGE
    -- Business rules:
    -- R6.1: Application must exist.
    -- R6.2: Application must be APPROVED.
    -- R6.3: Application must belong to the specified beneficiary.
    -- R6.4: Application must be for a FOOD benefit.
    -- R6.5: Beneficiary must exist and be ACTIVE.
    -- R6.6: Beneficiary must be at least 60 years old.
    -- R6.7: Provider must exist and be ACTIVE.
    -- R6.8: Benefit description is required.
    -- R6.9: Discount amount cannot be negative.
    -- R6.10: Usage status must be USED or CANCELLED.
    -- R6.11: Transaction reference must be unique when supplied.
    -- R6.12: Usage date and recording timestamp must be recorded.
    -- ========================================================

    PROCEDURE RECORD_FOOD_BENEFIT_USAGE(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PROVIDER_ID IN NUMBER,
        P_RECORDED_BY IN NUMBER,
        P_BENEFIT_DESCRIPTION IN VARCHAR2,
        P_DISCOUNT_AMOUNT IN NUMBER,
        P_USAGE_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_NOTES IN VARCHAR2,
        P_USAGE_ID OUT NUMBER
    ) IS

        V_APPLICATION_STATUS BENEFIT_APPLICATIONS.APPLICATION_STATUS%TYPE;
        V_APPLICATION_BENEFICIARY BENEFIT_APPLICATIONS.BENEFICIARY_ID%TYPE;
        V_BENEFIT_CATEGORY BENEFIT_TYPES.BENEFIT_CATEGORY%TYPE;
        V_BENEFICIARY_STATUS BENEFICIARIES.BENEFICIARY_STATUS%TYPE;
        V_DATE_OF_BIRTH BENEFICIARIES.DATE_OF_BIRTH%TYPE;
        V_PROVIDER_STATUS SERVICE_PROVIDERS.PROVIDER_STATUS%TYPE;
        V_USAGE_STATUS BENEFIT_USAGE.USAGE_STATUS%TYPE;
        V_REFERENCE_COUNT NUMBER;

    BEGIN

        -- R6.1: Application ID is required.
        IF P_APPLICATION_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(-20234, 'Application ID is required.');
        END IF;

        -- R6.2: Application must exist.
        BEGIN
            SELECT
                A.APPLICATION_STATUS,
                A.BENEFICIARY_ID,
                T.BENEFIT_CATEGORY
            INTO
                V_APPLICATION_STATUS,
                V_APPLICATION_BENEFICIARY,
                V_BENEFIT_CATEGORY
            FROM BENEFIT_APPLICATIONS A
            JOIN BENEFIT_TYPES T
                ON A.BENEFIT_TYPE_ID = T.BENEFIT_TYPE_ID
            WHERE A.APPLICATION_ID = P_APPLICATION_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20235, 'Application does not exist.');
        END;

        -- R6.3: Application must be approved.
        IF V_APPLICATION_STATUS <> 'APPROVED' THEN
            RAISE_APPLICATION_ERROR(-20236, 'Food usage requires an approved application.');
        END IF;

        -- R6.4: Beneficiary ID is required.
        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(-20237, 'Beneficiary ID is required.');
        END IF;

        -- R6.5: Application must belong to the specified beneficiary.
        IF V_APPLICATION_BENEFICIARY <> P_BENEFICIARY_ID THEN
            RAISE_APPLICATION_ERROR(-20238, 'Beneficiary does not match the application.');
        END IF;

        -- R6.6: Application must be for a food benefit.
        IF V_BENEFIT_CATEGORY <> 'FOOD' THEN
            RAISE_APPLICATION_ERROR(-20239, 'Only FOOD benefit applications can record food usage.');
        END IF;

        -- R6.7: Beneficiary must exist and be active.
        BEGIN
            SELECT
                BENEFICIARY_STATUS,
                DATE_OF_BIRTH
            INTO
                V_BENEFICIARY_STATUS,
                V_DATE_OF_BIRTH
            FROM BENEFICIARIES
            WHERE BENEFICIARY_ID = P_BENEFICIARY_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20240, 'Beneficiary does not exist.');
        END;

        IF V_BENEFICIARY_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20241, 'Beneficiary is not active.');
        END IF;

        -- R6.8: Beneficiary must be at least 60 years old.
        VALIDATE_ELDERLY_AGE(V_DATE_OF_BIRTH);

        -- R6.9: Provider ID is required.
        IF P_PROVIDER_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(-20242, 'Service provider ID is required.');
        END IF;

        -- R6.10: Provider must exist and be active.
        BEGIN
            SELECT PROVIDER_STATUS
            INTO V_PROVIDER_STATUS
            FROM SERVICE_PROVIDERS
            WHERE PROVIDER_ID = P_PROVIDER_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20243, 'Service provider does not exist.');
        END;

        IF V_PROVIDER_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20244, 'Service provider is not active.');
        END IF;

        -- R6.11: Benefit description is required.
        VALIDATE_REQUIRED_TEXT(
            P_BENEFIT_DESCRIPTION,
            'Benefit description'
        );

        -- R6.12: Discount amount cannot be negative.
        IF P_DISCOUNT_AMOUNT < 0 THEN
            RAISE_APPLICATION_ERROR(-20245, 'Discount amount cannot be negative.');
        END IF;

        -- R6.13: Usage status must be USED or CANCELLED.
        V_USAGE_STATUS := UPPER(TRIM(P_USAGE_STATUS));

        IF V_USAGE_STATUS IS NULL
           OR V_USAGE_STATUS NOT IN ('USED', 'CANCELLED') THEN
            RAISE_APPLICATION_ERROR(-20246, 'Invalid usage status. Use USED or CANCELLED.');
        END IF;

        -- R6.14: Transaction reference must be unique when supplied.
        IF P_TRANSACTION_REFERENCE IS NOT NULL THEN

            SELECT COUNT(*)
            INTO V_REFERENCE_COUNT
            FROM BENEFIT_USAGE
            WHERE TRANSACTION_REFERENCE = TRIM(P_TRANSACTION_REFERENCE);

            IF V_REFERENCE_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(-20247, 'Usage transaction reference already exists.');
            END IF;

        END IF;

        -- R6.15: Record food benefit usage.
        INSERT INTO BENEFIT_USAGE (
            APPLICATION_ID,
            BENEFICIARY_ID,
            PROVIDER_ID,
            RECORDED_BY,
            USAGE_DATE,
            BENEFIT_DESCRIPTION,
            DISCOUNT_AMOUNT,
            USAGE_STATUS,
            TRANSACTION_REFERENCE,
            NOTES,
            RECORDED_AT
        )
        VALUES (
            P_APPLICATION_ID,
            P_BENEFICIARY_ID,
            P_PROVIDER_ID,
            P_RECORDED_BY,
            SYSDATE,
            TRIM(P_BENEFIT_DESCRIPTION),
            P_DISCOUNT_AMOUNT,
            V_USAGE_STATUS,
            TRIM(P_TRANSACTION_REFERENCE),
            P_NOTES,
            SYSTIMESTAMP
        )
        RETURNING USAGE_ID INTO P_USAGE_ID;

        DBMS_OUTPUT.PUT_LINE('SUCCESS: Food benefit usage recorded.');
        DBMS_OUTPUT.PUT_LINE('USAGE ID: ' || P_USAGE_ID);
        DBMS_OUTPUT.PUT_LINE('APPLICATION ID: ' || P_APPLICATION_ID);
        DBMS_OUTPUT.PUT_LINE('BENEFICIARY ID: ' || P_BENEFICIARY_ID);
        DBMS_OUTPUT.PUT_LINE('PROVIDER ID: ' || P_PROVIDER_ID);
        DBMS_OUTPUT.PUT_LINE('USAGE STATUS: ' || V_USAGE_STATUS);

    END RECORD_FOOD_BENEFIT_USAGE;

END RECBMS_BUSINESS_PKG;
/

SHOW ERRORS PACKAGE BODY RECBMS_BUSINESS_PKG;
