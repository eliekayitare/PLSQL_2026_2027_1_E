
SET SERVEROUTPUT ON;

-- =========================================================
-- REQUIREMENT 4: ROLES AND ACCESS TESTS
-- NannyConnect Rwanda
-- These tests expect access-denied errors.
-- =========================================================

DECLARE
    v_job_id NUMBER;

    PROCEDURE CHECK_RESULT(
        p_test_name     IN VARCHAR2,
        p_expected_code IN NUMBER,
        p_actual_code   IN NUMBER
    )
    IS
    BEGIN
        IF p_actual_code = p_expected_code THEN
            DBMS_OUTPUT.PUT_LINE('PASS: ' || p_test_name);
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'FAIL: ' || p_test_name ||
                ' | Expected SQLCODE ' || p_expected_code ||
                ' | Received ' || p_actual_code
            );
        END IF;
    END CHECK_RESULT;

BEGIN
    -- TEST 1: Inactive parent cannot post a vacancy.
    BEGIN
        NANNY_BUSINESS_RULES.POST_JOB(
            p_user_id             => 10,
            p_job_title           => 'Access Test',
            p_job_description     => 'Access test only',
            p_work_type           => 'FULL_TIME',
            p_work_location       => 'Kigali',
            p_salary_offer        => 100000,
            p_required_experience => 1,
            p_deadline            => SYSDATE + 30,
            p_job_id              => v_job_id
        );

        CHECK_RESULT('Inactive parent cannot post a job', -20001, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Inactive parent cannot post a job', -20001, SQLCODE);
    END;

    -- TEST 2: Inactive nanny cannot apply for a vacancy.
    BEGIN
        NANNY_BUSINESS_RULES.APPLY_FOR_JOB(
            p_user_id         => 720,
            p_job_id          => 351,
            p_cover_letter    => 'Access test only',
            p_proposed_salary => 100000,
            p_application_id  => v_job_id
        );

        CHECK_RESULT('Inactive nanny cannot apply', -20001, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Inactive nanny cannot apply', -20001, SQLCODE);
    END;

    -- TEST 3: Active nanny cannot post a parent vacancy.
    BEGIN
        NANNY_BUSINESS_RULES.POST_JOB(
            p_user_id             => 701,
            p_job_title           => 'Access Test',
            p_job_description     => 'Access test only',
            p_work_type           => 'FULL_TIME',
            p_work_location       => 'Kigali',
            p_salary_offer        => 100000,
            p_required_experience => 1,
            p_deadline            => SYSDATE + 30,
            p_job_id              => v_job_id
        );

        CHECK_RESULT('Active nanny cannot post a job', -20002, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Active nanny cannot post a job', -20002, SQLCODE);
    END;

    -- TEST 4: Active parent cannot apply as a nanny.
    BEGIN
        NANNY_BUSINESS_RULES.APPLY_FOR_JOB(
            p_user_id         => 1,
            p_job_id          => 351,
            p_cover_letter    => 'Access test only',
            p_proposed_salary => 100000,
            p_application_id  => v_job_id
        );

        CHECK_RESULT('Active parent cannot apply as nanny', -20002, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Active parent cannot apply as nanny', -20002, SQLCODE);
    END;

    -- TEST 5: Active parent cannot access administrator reports.
    BEGIN
        NANNY_BUSINESS_RULES.ADMIN_SYSTEM_REPORT(
            p_admin_user_id => 1
        );

        CHECK_RESULT('Active parent cannot access admin report', -20002, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Active parent cannot access admin report', -20002, SQLCODE);
    END;

    -- TEST 6: Active parent cannot run administrator data cleaning.
    BEGIN
        CLEAN_LFS_2025(1);

        CHECK_RESULT('Active parent cannot run data cleaning', -20020, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Active parent cannot run data cleaning', -20020, SQLCODE);
    END;

    -- TEST 7: Active nanny cannot run administrator data cleaning.
    BEGIN
        CLEAN_LFS_2025(701);

        CHECK_RESULT('Active nanny cannot run data cleaning', -20020, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Active nanny cannot run data cleaning', -20020, SQLCODE);
    END;

    -- TEST 8: Inactive parent cannot run administrator data cleaning.
    BEGIN
        CLEAN_LFS_2025(10);

        CHECK_RESULT('Inactive parent cannot run data cleaning', -20019, 0);
    EXCEPTION
        WHEN OTHERS THEN
            CHECK_RESULT('Inactive parent cannot run data cleaning', -20019, SQLCODE);
    END;

END;
/

PROMPT REQUIREMENT 4 ACCESS TESTS COMPLETED
