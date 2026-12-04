
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 6: HISTORY AND AUDIT
-- FILE: 04_test_audit_triggers.sql
-- PURPOSE: Test automatic history recording.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_test_job_id NUMBER;
    v_parent_id   NUMBER;
    v_audit_count NUMBER;
BEGIN
    -- Find an existing parent for the test vacancy.
    SELECT MIN(PARENT_ID)
    INTO v_parent_id
    FROM PARENTS;

    IF v_parent_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20031,
            'No parent profile is available for the audit test.'
        );
    END IF;

    -- Insert the temporary test vacancy.
    INSERT INTO JOB_POSTINGS (
        PARENT_ID,
        JOB_TITLE,
        JOB_DESCRIPTION,
        WORK_TYPE,
        WORK_LOCATION,
        SALARY_OFFER,
        REQUIRED_EXPERIENCE,
        JOB_STATUS,
        POSTED_AT,
        APPLICATION_DEADLINE
    )
    VALUES (
        v_parent_id,
        'AUDIT TEST VACANCY',
        'Temporary vacancy for testing Requirement 6.',
        'FULL_TIME',
        'KIGALI',
        150000,
        1,
        'OPEN',
        SYSTIMESTAMP,
        SYSDATE + 30
    );

    -- Retrieve the inserted test vacancy ID.
    SELECT MAX(JOB_ID)
    INTO v_test_job_id
    FROM JOB_POSTINGS
    WHERE PARENT_ID = v_parent_id
      AND JOB_TITLE = 'AUDIT TEST VACANCY'
      AND JOB_DESCRIPTION =
          'Temporary vacancy for testing Requirement 6.';

    IF v_test_job_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20032,
            'The test vacancy could not be identified.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test vacancy created. ID: ' || v_test_job_id
    );

    -- Update the test vacancy.
    UPDATE JOB_POSTINGS
    SET JOB_STATUS = 'CLOSED'
    WHERE JOB_ID = v_test_job_id;

    DBMS_OUTPUT.PUT_LINE(
        'Test vacancy updated.'
    );

    -- Check the history records.
    SELECT COUNT(*)
    INTO v_audit_count
    FROM NANNY_HISTORY_AUDIT
    WHERE TABLE_NAME = 'JOB_POSTINGS'
      AND RECORD_ID = v_test_job_id;

    DBMS_OUTPUT.PUT_LINE(
        'History records created: ' || v_audit_count
    );

    IF v_audit_count <> 2 THEN
        RAISE_APPLICATION_ERROR(
            -20030,
            'Audit test failed. Expected two history records.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: INSERT and UPDATE history records were created.'
    );

    -- Display the recorded actions.
    FOR r IN (
        SELECT
            ACTION_TYPE,
            OLD_VALUES,
            NEW_VALUES,
            DB_SESSION_USER,
            CHANGED_AT
        FROM NANNY_HISTORY_AUDIT
        WHERE TABLE_NAME = 'JOB_POSTINGS'
          AND RECORD_ID = v_test_job_id
        ORDER BY AUDIT_ID
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            'ACTION: ' || r.ACTION_TYPE
        );

        DBMS_OUTPUT.PUT_LINE(
            'OLD VALUES: ' ||
            DBMS_LOB.SUBSTR(r.OLD_VALUES, 300, 1)
        );

        DBMS_OUTPUT.PUT_LINE(
            'NEW VALUES: ' ||
            DBMS_LOB.SUBSTR(r.NEW_VALUES, 300, 1)
        );

        DBMS_OUTPUT.PUT_LINE(
            'DATABASE USER: ' || r.DB_SESSION_USER
        );
    END LOOP;

    -- Remove all test changes.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'Test transaction rolled back.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- Confirm that the test vacancy was removed.
SELECT COUNT(*) AS TEST_VACANCY_REMAINS
FROM JOB_POSTINGS
WHERE JOB_TITLE = 'AUDIT TEST VACANCY'
  AND JOB_DESCRIPTION =
      'Temporary vacancy for testing Requirement 6.';

-- Confirm that the audit records were also rolled back.
SELECT COUNT(*) AS TEST_AUDIT_RECORDS_REMAINS
FROM NANNY_HISTORY_AUDIT
WHERE TABLE_NAME = 'JOB_POSTINGS'
  AND NEW_VALUES LIKE '%AUDIT TEST VACANCY%';
