
CREATE OR REPLACE PROCEDURE PR_CLEAN_FINDBACK_DATA
AS
    v_count NUMBER;

    PROCEDURE report_issue(
        p_check_name IN VARCHAR2,
        p_sql        IN VARCHAR2
    )
    IS
    BEGIN
        EXECUTE IMMEDIATE p_sql INTO v_count;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(p_check_name, 42) || ': ' || v_count
        );
    END report_issue;

BEGIN
    DBMS_OUTPUT.PUT_LINE('FINDBACK DATA QUALITY REPORT');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------------');

    report_issue(
        'Items without valid categories',
        'SELECT COUNT(*) FROM ITEMS I
         WHERE NOT EXISTS (
             SELECT 1 FROM CATEGORIES C
             WHERE C.CATEGORY_ID = I.CATEGORY_ID
         )'
    );

    report_issue(
        'Items without names',
        'SELECT COUNT(*) FROM ITEMS
         WHERE ITEM_NAME IS NULL OR TRIM(ITEM_NAME) IS NULL'
    );

    report_issue(
        'Reports with invalid types',
        'SELECT COUNT(*) FROM REPORTS
         WHERE REPORT_TYPE IS NULL
            OR REPORT_TYPE NOT IN (''LOST'', ''FOUND'')'
    );

    report_issue(
        'Reports with future incident dates',
        'SELECT COUNT(*) FROM REPORTS
         WHERE INCIDENT_DATE > SYSTIMESTAMP'
    );

    report_issue(
        'Reports with future reporting dates',
        'SELECT COUNT(*) FROM REPORTS
         WHERE REPORTED_AT > SYSTIMESTAMP'
    );

    report_issue(
        'Incidents after reporting dates',
        'SELECT COUNT(*) FROM REPORTS
         WHERE INCIDENT_DATE > REPORTED_AT'
    );

    report_issue(
        'Reports with missing items',
        'SELECT COUNT(*) FROM REPORTS R
         WHERE NOT EXISTS (
             SELECT 1 FROM ITEMS I WHERE I.ITEM_ID = R.ITEM_ID
         )'
    );

    report_issue(
        'Reports with missing users',
        'SELECT COUNT(*) FROM REPORTS R
         WHERE NOT EXISTS (
             SELECT 1 FROM USERS U WHERE U.USER_ID = R.USER_ID
         )'
    );

    report_issue(
        'Reports with missing locations',
        'SELECT COUNT(*) FROM REPORTS R
         WHERE NOT EXISTS (
             SELECT 1 FROM LOCATIONS L
             WHERE L.LOCATION_ID = R.LOCATION_ID
         )'
    );

    report_issue(
        'Claims with missing reports',
        'SELECT COUNT(*) FROM CLAIMS C
         WHERE NOT EXISTS (
             SELECT 1 FROM REPORTS R
             WHERE R.REPORT_ID = C.FOUND_REPORT_ID
         )'
    );

    report_issue(
        'Claims not linked to FOUND reports',
        'SELECT COUNT(*) FROM CLAIMS C
         WHERE NOT EXISTS (
             SELECT 1 FROM REPORTS R
             WHERE R.REPORT_ID = C.FOUND_REPORT_ID
               AND R.REPORT_TYPE = ''FOUND''
         )'
    );

    report_issue(
        'Claims with missing claimants',
        'SELECT COUNT(*) FROM CLAIMS C
         WHERE NOT EXISTS (
             SELECT 1 FROM USERS U
             WHERE U.USER_ID = C.CLAIMANT_ID
         )'
    );

    report_issue(
        'Evidence with missing claims',
        'SELECT COUNT(*) FROM EVIDENCE E
         WHERE NOT EXISTS (
             SELECT 1 FROM CLAIMS C
             WHERE C.CLAIM_ID = E.CLAIM_ID
         )'
    );

    report_issue(
        'Evidence without types',
        'SELECT COUNT(*) FROM EVIDENCE
         WHERE EVIDENCE_TYPE IS NULL
            OR TRIM(EVIDENCE_TYPE) IS NULL'
    );

    report_issue(
        'Evidence without descriptions',
        'SELECT COUNT(*) FROM EVIDENCE
         WHERE EVIDENCE_DESCRIPTION IS NULL
            OR TRIM(EVIDENCE_DESCRIPTION) IS NULL'
    );

    report_issue(
        'Locations without names',
        'SELECT COUNT(*) FROM LOCATIONS
         WHERE LOCATION_NAME IS NULL
            OR TRIM(LOCATION_NAME) IS NULL'
    );

    report_issue(
        'Locations without districts',
        'SELECT COUNT(*) FROM LOCATIONS
         WHERE DISTRICT IS NULL OR TRIM(DISTRICT) IS NULL'
    );

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Inspection complete. No records were modified.');
END PR_CLEAN_FINDBACK_DATA;
/
