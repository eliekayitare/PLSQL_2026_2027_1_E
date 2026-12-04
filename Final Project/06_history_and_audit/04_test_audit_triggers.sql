
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 6: HISTORY AND AUDIT
-- FILE: 04_test_audit_triggers.sql
-- PURPOSE: Test INSERT and UPDATE audit records.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_parent_id       NUMBER;
    v_actor_user_id   NUMBER;
    v_job_id          NUMBER;
    v_audit_count     NUMBER;
    v_expected_actor  NUMBER;
BEGIN
    -- Get an existing parent and the associated application user.
    SELECT PARENT_ID, USER_ID
    INTO v_parent_id, v_actor_user_id
    FROM PARENTS
    WHERE PARENT_ID = (
        SELECT MIN(PARENT_ID)
        FROM PARENTS
    );

    v_expected_actor := v_actor_user_id;

    -- Set the audit actor before performing the test actions.
    NANNY_AUDIT_CONTEXT.SET_ACTOR(v_actor_user_id);

    -- INSERT test.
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
    )
    RETURNING JOB_ID INTO v_job_id;

    DBMS_OUTPUT.PUT_LINE('INSERT TEST COMPLETED.');
    DBMS_OUTPUT.PUT_LINE('TEST JOB ID: ' || v_job_id);

    -- UPDATE test.
    UPDATE JOB_POSTINGS
    SET JOB_STATUS = 'CLOSED'
    WHERE JOB_ID = v_job_id;

    DBMS_OUTPUT.PUT_LINE('UPDATE TEST COMPLETED.');

    -- Confirm that both audit records were created.
    SELECT COUNT(*)
    INTO v_audit_count
    FROM NANNY_HISTORY_AUDIT
    WHERE TABLE_NAME = 'JOB_POSTINGS'
      AND RECORD_ID = v_job_id
      AND ACTION_TYPE IN ('INSERT', 'UPDATE');

    DBMS_OUTPUT.PUT_LINE(
        'EXPECTED AUDIT RECORDS: 2'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ACTUAL AUDIT RECORDS: ' || v_audit_count
    );

    IF v_audit_count <> 2 THEN
        RAISE_APPLICATION_ERROR(
            -20031,
            'Expected two audit records for the test vacancy.'
        );
    END IF;

    -- Display the audit history, including the actor ID.
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('AUDIT HISTORY DETAILS');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    FOR r IN (
        SELECT
            ACTION_TYPE,
            ACTOR_USER_ID,
            DB_SESSION_USER,
            OLD_VALUES,
            NEW_VALUES,
            CHANGED_AT
        FROM NANNY_HISTORY_AUDIT
        WHERE TABLE_NAME = 'JOB_POSTINGS'
          AND RECORD_ID = v_job_id
        ORDER BY AUDIT_ID
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'ACTION: ' || r.ACTION_TYPE
        );

        DBMS_OUTPUT.PUT_LINE(
            'ACTOR USER ID: ' || NVL(TO_CHAR(r.ACTOR_USER_ID), 'NULL')
        );

        DBMS_OUTPUT.PUT_LINE(
            'EXPECTED ACTOR ID: ' || v_expected_actor
        );

        DBMS_OUTPUT.PUT_LINE(
            'DATABASE SESSION USER: ' || r.DB_SESSION_USER
        );

        DBMS_OUTPUT.PUT_LINE(
            'OLD VALUES: ' ||
            NVL(DBMS_LOB.SUBSTR(r.OLD_VALUES, 3000, 1), 'NULL')
        );

        DBMS_OUTPUT.PUT_LINE(
            'NEW VALUES: ' ||
            NVL(DBMS_LOB.SUBSTR(r.NEW_VALUES, 3000, 1), 'NULL')
        );

        DBMS_OUTPUT.PUT_LINE(
            'CHANGED AT: ' ||
            TO_CHAR(r.CHANGED_AT, 'YYYY-MM-DD HH24:MI:SS')
        );

        IF r.ACTOR_USER_ID IS NULL
           OR r.ACTOR_USER_ID <> v_expected_actor THEN
            RAISE_APPLICATION_ERROR(
                -20032,
                'Audit actor ID does not match the expected user.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    END LOOP;

    -- Clear the actor context.
    NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;

    -- Roll back the test vacancy and its audit records.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('TEST TRANSACTION ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
        ROLLBACK;
        RAISE;
END;
/

-- ============================================================
-- VERIFY THAT THE TEST DATA WAS RESTORED
-- Expected: both counts are 0.
-- ============================================================

SELECT
    COUNT(*) AS TEST_VACANCY_REMAINS
FROM JOB_POSTINGS
WHERE JOB_TITLE = 'AUDIT TEST VACANCY'
  AND JOB_DESCRIPTION = 'Temporary vacancy for testing Requirement 6.';

SELECT
    COUNT(*) AS TEST_AUDIT_RECORDS_REMAIN
FROM NANNY_HISTORY_AUDIT
WHERE TABLE_NAME = 'JOB_POSTINGS'
  AND OLD_VALUES IS NOT NULL
  AND DBMS_LOB.INSTR(OLD_VALUES, 'AUDIT TEST VACANCY') > 0
   OR TABLE_NAME = 'JOB_POSTINGS'
  AND NEW_VALUES IS NOT NULL
  AND DBMS_LOB.INSTR(NEW_VALUES, 'AUDIT TEST VACANCY') > 0;
