CREATE OR REPLACE PROCEDURE PR_SUBMIT_CLAIM (
    p_found_report_id IN NUMBER,
    p_claimant_id     IN NUMBER,
    p_claim_details   IN VARCHAR2,
    p_claim_id        OUT NUMBER
)
AS
    v_count NUMBER;
    
BEGIN
    IF p_claim_details IS NULL
       OR LENGTH(TRIM(p_claim_details)) = 0 THEN
        RAISE_APPLICATION_ERROR(-20110,
            'Claim details are required.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM USERS
    WHERE USER_ID = p_claimant_id
      AND ACCOUNT_STATUS = 'ACTIVE';

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20111,
            'Claimant does not exist or is not active.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM REPORTS
    WHERE REPORT_ID = p_found_report_id
      AND REPORT_TYPE = 'FOUND';

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20112,
            'A valid FOUND report is required.');
    END IF;

    INSERT INTO CLAIMS (
        FOUND_REPORT_ID,
        CLAIMANT_ID,
        CLAIM_DETAILS
    )
    VALUES (
        p_found_report_id,
        p_claimant_id,
        TRIM(p_claim_details)
    )
    RETURNING CLAIM_ID INTO p_claim_id;

    FB_SUPPORT_PKG.LOG_ACTION(
        p_claimant_id,
        'CLAIM_SUBMITTED',
        'CLAIMS',
        p_claim_id,
        NULL,
        'PENDING',
        'Ownership claim submitted.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Claim submitted successfully. ID: ' || p_claim_id
    );
END;
/