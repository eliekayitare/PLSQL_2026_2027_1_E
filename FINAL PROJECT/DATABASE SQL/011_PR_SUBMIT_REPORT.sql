CREATE OR REPLACE PROCEDURE PR_SUBMIT_REPORT (
    p_item_id          IN NUMBER,
    p_user_id          IN NUMBER,
    p_location_id      IN NUMBER,
    p_report_type      IN VARCHAR2,
    p_incident_date    IN TIMESTAMP,
    p_additional_details IN VARCHAR2 DEFAULT NULL,
    p_report_id        OUT NUMBER
)
AS
    v_count NUMBER;
BEGIN
    IF p_report_type NOT IN ('LOST', 'FOUND') THEN
        RAISE_APPLICATION_ERROR(-20101,
            'Report type must be LOST or FOUND.');
    END IF;

    IF p_incident_date IS NULL THEN
        RAISE_APPLICATION_ERROR(-20102,
            'Incident date is required.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM USERS
    WHERE USER_ID = p_user_id
      AND ACCOUNT_STATUS = 'ACTIVE';

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20103,
            'User does not exist or is not active.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM ITEMS
    WHERE ITEM_ID = p_item_id;

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20104,
            'Item does not exist.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM LOCATIONS
    WHERE LOCATION_ID = p_location_id;

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20105,
            'Location does not exist.');
    END IF;

    INSERT INTO REPORTS (
        ITEM_ID, USER_ID, LOCATION_ID,
        REPORT_TYPE, INCIDENT_DATE, ADDITIONAL_DETAILS
    )
    VALUES (
        p_item_id, p_user_id, p_location_id,
        p_report_type, p_incident_date, p_additional_details
    )
    RETURNING REPORT_ID INTO p_report_id;

    FB_SUPPORT_PKG.LOG_ACTION(
        p_user_id,
        'REPORT_SUBMITTED',
        'REPORTS',
        p_report_id,
        NULL,
        'OPEN',
        'New ' || p_report_type || ' report submitted.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Report submitted successfully. ID: ' || p_report_id
    );
END;
/