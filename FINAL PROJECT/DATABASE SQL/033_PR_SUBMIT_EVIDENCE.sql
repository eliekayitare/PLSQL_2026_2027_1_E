CREATE OR REPLACE PROCEDURE PR_SUBMIT_EVIDENCE (
    p_claim_id            IN NUMBER,
    p_evidence_type       IN VARCHAR2,
    p_evidence_description IN VARCHAR2,
    p_file_reference      IN VARCHAR2 DEFAULT NULL,
    p_evidence_id         OUT NUMBER
)
AS
    v_claimant_id NUMBER;
BEGIN
    IF p_evidence_type IS NULL
       OR TRIM(p_evidence_type) IS NULL THEN
        RAISE_APPLICATION_ERROR(-20120,
            'Evidence type is required.');
    END IF;

    IF p_evidence_description IS NULL
       OR TRIM(p_evidence_description) IS NULL THEN
        RAISE_APPLICATION_ERROR(-20121,
            'Evidence description is required.');
    END IF;

    SELECT CLAIMANT_ID
    INTO v_claimant_id
    FROM CLAIMS
    WHERE CLAIM_ID = p_claim_id;

    INSERT INTO EVIDENCE (
        CLAIM_ID,
        EVIDENCE_TYPE,
        EVIDENCE_DESCRIPTION,
        FILE_REFERENCE
    )
    VALUES (
        p_claim_id,
        TRIM(p_evidence_type),
        TRIM(p_evidence_description),
        p_file_reference
    )
    RETURNING EVIDENCE_ID INTO p_evidence_id;

    FB_SUPPORT_PKG.LOG_ACTION(
        v_claimant_id,
        'EVIDENCE_SUBMITTED',
        'EVIDENCE',
        p_evidence_id,
        NULL,
        'SUBMITTED',
        'Evidence submitted for claim ' || p_claim_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'Evidence submitted successfully. ID: ' || p_evidence_id
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20122,
            'The specified claim does not exist.');
END;
/