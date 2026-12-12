CREATE OR REPLACE PACKAGE BODY NANNY_BUSINESS_RULES AS

    ------------------------------------------------------------
    -- PRIVATE PROCEDURE: CHECK_USER_ROLE
    ------------------------------------------------------------
    PROCEDURE CHECK_USER_ROLE(
        p_user_id        IN NUMBER,
        p_required_role  IN VARCHAR2
    ) IS
        v_user_role      USERS.USER_ROLE%TYPE;
        v_account_status USERS.ACCOUNT_STATUS%TYPE;
    BEGIN
        SELECT USER_ROLE, ACCOUNT_STATUS
        INTO v_user_role, v_account_status
        FROM USERS
        WHERE USER_ID = p_user_id;

        IF v_account_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'Your account is inactive. You cannot perform this action.'
            );
        END IF;

        IF v_user_role <> UPPER(TRIM(p_required_role)) THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'You do not have permission to perform this action.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'The specified user account does not exist.'
            );
    END CHECK_USER_ROLE;


    ------------------------------------------------------------
    -- BR1: POST_JOB
    -- Only a registered parent can post a vacancy.
    ------------------------------------------------------------
    PROCEDURE POST_JOB(
        p_user_id              IN NUMBER,
        p_job_title            IN VARCHAR2,
        p_job_description      IN VARCHAR2,
        p_work_type            IN VARCHAR2,
        p_work_location        IN VARCHAR2,
        p_salary_offer         IN NUMBER,
        p_required_experience  IN NUMBER,
        p_deadline             IN DATE,
        p_job_id               OUT NUMBER
    ) IS
        v_parent_id PARENTS.PARENT_ID%TYPE;
    BEGIN
        CHECK_USER_ROLE(p_user_id, 'PARENT');

        BEGIN
            SELECT PARENT_ID
            INTO v_parent_id
            FROM PARENTS
            WHERE USER_ID = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20004,
                    'You must complete parent registration before posting a vacancy.'
                );
        END;

        NANNY_AUDIT_CONTEXT.SET_ACTOR(p_user_id);

        BEGIN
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
                p_job_title,
                p_job_description,
                p_work_type,
                p_work_location,
                p_salary_offer,
                p_required_experience,
                'OPEN',
                SYSDATE,
                p_deadline
            )
            RETURNING JOB_ID INTO p_job_id;

            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;

        EXCEPTION
            WHEN OTHERS THEN
                NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
                RAISE;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'Vacancy posted successfully. Job ID: ' || p_job_id
        );

    END POST_JOB;


    ------------------------------------------------------------
    -- BR2, BR3 AND BR5: APPLY_FOR_JOB
    ------------------------------------------------------------
    PROCEDURE APPLY_FOR_JOB(
        p_user_id          IN NUMBER,
        p_job_id           IN NUMBER,
        p_cover_letter     IN VARCHAR2,
        p_proposed_salary  IN NUMBER,
        p_application_id   OUT NUMBER
    ) IS
        v_nanny_id       NANNIES.NANNY_ID%TYPE;
        v_profile_status NANNIES.PROFILE_STATUS%TYPE;
        v_availability   NANNIES.AVAILABILITY_STATUS%TYPE;
        v_job_status     JOB_POSTINGS.JOB_STATUS%TYPE;
        v_parent_id      JOB_POSTINGS.PARENT_ID%TYPE;
    BEGIN
        CHECK_USER_ROLE(p_user_id, 'NANNY');

        BEGIN
            SELECT
                NANNY_ID,
                PROFILE_STATUS,
                AVAILABILITY_STATUS
            INTO
                v_nanny_id,
                v_profile_status,
                v_availability
            FROM NANNIES
            WHERE USER_ID = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20005,
                    'You must complete nanny registration before applying for a vacancy.'
                );
        END;

        IF v_profile_status <> 'APPROVED' THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'Your nanny profile must be approved before applying for a vacancy.'
            );
        END IF;

        IF v_availability IS NULL
           OR UPPER(TRIM(v_availability)) <> 'AVAILABLE' THEN
            RAISE_APPLICATION_ERROR(
                -20007,
                'You must be available before applying for a vacancy.'
            );
        END IF;

        BEGIN
            SELECT JOB_STATUS, PARENT_ID
            INTO v_job_status, v_parent_id
            FROM JOB_POSTINGS
            WHERE JOB_ID = p_job_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20008,
                    'The specified job vacancy does not exist.'
                );
        END;

        IF v_job_status <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(
                -20009,
                'You can only apply for an open job vacancy.'
            );
        END IF;

        NANNY_AUDIT_CONTEXT.SET_ACTOR(p_user_id);

        BEGIN
            INSERT INTO APPLICATIONS (
                JOB_ID,
                NANNY_ID,
                APPLICATION_DATE,
                COVER_LETTER,
                PROPOSED_SALARY,
                APPLICATION_STATUS,
                PARENT_ID
            )
            VALUES (
                p_job_id,
                v_nanny_id,
                SYSDATE,
                p_cover_letter,
                p_proposed_salary,
                'PENDING',
                v_parent_id
            )
            RETURNING APPLICATION_ID INTO p_application_id;

            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;

        EXCEPTION
            WHEN OTHERS THEN
                NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
                RAISE;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'Application submitted successfully. Application ID: '
            || p_application_id
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
            RAISE_APPLICATION_ERROR(
                -20010,
                'You have already applied for this job vacancy.'
            );

        WHEN OTHERS THEN
            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
            RAISE;
    END APPLY_FOR_JOB;


    ------------------------------------------------------------
    -- BR4: UPDATE_OWN_JOB
    ------------------------------------------------------------
    PROCEDURE UPDATE_OWN_JOB(
        p_user_id              IN NUMBER,
        p_job_id               IN NUMBER,
        p_job_title            IN VARCHAR2,
        p_job_description      IN VARCHAR2,
        p_work_type            IN VARCHAR2,
        p_work_location        IN VARCHAR2,
        p_salary_offer         IN NUMBER,
        p_required_experience  IN NUMBER,
        p_deadline             IN DATE
    ) IS
        v_parent_id PARENTS.PARENT_ID%TYPE;
    BEGIN
        CHECK_USER_ROLE(p_user_id, 'PARENT');

        BEGIN
            SELECT PARENT_ID
            INTO v_parent_id
            FROM PARENTS
            WHERE USER_ID = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20004,
                    'Parent registration is required to manage job vacancies.'
                );
        END;

        NANNY_AUDIT_CONTEXT.SET_ACTOR(p_user_id);

        BEGIN
            UPDATE JOB_POSTINGS
            SET
                JOB_TITLE = p_job_title,
                JOB_DESCRIPTION = p_job_description,
                WORK_TYPE = p_work_type,
                WORK_LOCATION = p_work_location,
                SALARY_OFFER = p_salary_offer,
                REQUIRED_EXPERIENCE = p_required_experience,
                APPLICATION_DEADLINE = p_deadline
            WHERE JOB_ID = p_job_id
              AND PARENT_ID = v_parent_id;

            IF SQL%ROWCOUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20011,
                    'The vacancy does not exist or does not belong to you.'
                );
            END IF;

            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;

        EXCEPTION
            WHEN OTHERS THEN
                NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
                RAISE;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'Your job vacancy was updated successfully.'
        );

    END UPDATE_OWN_JOB;


    ------------------------------------------------------------
    -- BR4: CLOSE_OWN_JOB
    ------------------------------------------------------------
    PROCEDURE CLOSE_OWN_JOB(
        p_user_id IN NUMBER,
        p_job_id  IN NUMBER
    ) IS
        v_parent_id PARENTS.PARENT_ID%TYPE;
    BEGIN
        CHECK_USER_ROLE(p_user_id, 'PARENT');

        BEGIN
            SELECT PARENT_ID
            INTO v_parent_id
            FROM PARENTS
            WHERE USER_ID = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20004,
                    'Parent registration is required to manage job vacancies.'
                );
        END;

        NANNY_AUDIT_CONTEXT.SET_ACTOR(p_user_id);

        BEGIN
            UPDATE JOB_POSTINGS
            SET JOB_STATUS = 'CLOSED'
            WHERE JOB_ID = p_job_id
              AND PARENT_ID = v_parent_id
              AND JOB_STATUS = 'OPEN';

            IF SQL%ROWCOUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20012,
                    'The vacancy does not exist, does not belong to you, or is already closed.'
                );
            END IF;

            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;

        EXCEPTION
            WHEN OTHERS THEN
                NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
                RAISE;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'Your job vacancy was closed successfully.'
        );

    END CLOSE_OWN_JOB;


    ------------------------------------------------------------
    -- BR6 AND BR7: REVIEW_APPLICATION
    -- Records the acting parent in the audit log.
    ------------------------------------------------------------
    PROCEDURE REVIEW_APPLICATION(
        p_user_id         IN NUMBER,
        p_application_id  IN NUMBER,
        p_decision        IN VARCHAR2
    ) IS
        v_parent_id             PARENTS.PARENT_ID%TYPE;
        v_application_parent_id APPLICATIONS.PARENT_ID%TYPE;
        v_decision              VARCHAR2(30);
    BEGIN
        CHECK_USER_ROLE(p_user_id, 'PARENT');

        BEGIN
            SELECT PARENT_ID
            INTO v_parent_id
            FROM PARENTS
            WHERE USER_ID = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20004,
                    'Parent registration is required to review applications.'
                );
        END;

        v_decision := UPPER(TRIM(p_decision));

        IF v_decision IS NULL
           OR v_decision NOT IN ('ACCEPTED', 'REJECTED') THEN
            RAISE_APPLICATION_ERROR(
                -20013,
                'Invalid application decision. Use ACCEPTED or REJECTED.'
            );
        END IF;

        BEGIN
            SELECT PARENT_ID
            INTO v_application_parent_id
            FROM APPLICATIONS
            WHERE APPLICATION_ID = p_application_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20014,
                    'The specified application does not exist.'
                );
        END;

        IF v_application_parent_id <> v_parent_id THEN
            RAISE_APPLICATION_ERROR(
                -20015,
                'You cannot review an application for another parent''s vacancy.'
            );
        END IF;

        NANNY_AUDIT_CONTEXT.SET_ACTOR(p_user_id);

        BEGIN
            UPDATE APPLICATIONS
            SET APPLICATION_STATUS = v_decision
            WHERE APPLICATION_ID = p_application_id
              AND PARENT_ID = v_parent_id;

            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;

        EXCEPTION
            WHEN OTHERS THEN
                NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
                RAISE;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'Application ' || p_application_id
            || ' was updated to ' || v_decision || '.'
        );

    END REVIEW_APPLICATION;


    ------------------------------------------------------------
    -- BR8: ADMIN_SET_ACCOUNT_STATUS
    -- Records the acting administrator in the audit log.
    ------------------------------------------------------------
    PROCEDURE ADMIN_SET_ACCOUNT_STATUS(
        p_admin_user_id   IN NUMBER,
        p_target_user_id  IN NUMBER,
        p_new_status      IN VARCHAR2
    ) IS
        v_new_status USERS.ACCOUNT_STATUS%TYPE;
    BEGIN
        CHECK_USER_ROLE(p_admin_user_id, 'ADMIN');

        v_new_status := UPPER(TRIM(p_new_status));

        IF v_new_status IS NULL
           OR v_new_status NOT IN ('ACTIVE', 'INACTIVE') THEN
            RAISE_APPLICATION_ERROR(
                -20016,
                'Account status must be ACTIVE or INACTIVE.'
            );
        END IF;

        NANNY_AUDIT_CONTEXT.SET_ACTOR(p_admin_user_id);

        BEGIN
            UPDATE USERS
            SET ACCOUNT_STATUS = v_new_status
            WHERE USER_ID = p_target_user_id;

            IF SQL%ROWCOUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20017,
                    'The target user account was not found.'
                );
            END IF;

            NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;

        EXCEPTION
            WHEN OTHERS THEN
                NANNY_AUDIT_CONTEXT.CLEAR_ACTOR;
                RAISE;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'Account status updated successfully for user ID '
            || p_target_user_id || ': ' || v_new_status
        );

    END ADMIN_SET_ACCOUNT_STATUS;


    ------------------------------------------------------------
    -- BR8: ADMIN_SYSTEM_REPORT
    -- Read-only procedure. No audit actor is required.
    ------------------------------------------------------------
    PROCEDURE ADMIN_SYSTEM_REPORT(
        p_admin_user_id IN NUMBER
    ) IS
        v_total_users        NUMBER;
        v_active_users       NUMBER;
        v_inactive_users     NUMBER;
        v_total_parents      NUMBER;
        v_total_nannies      NUMBER;
        v_total_jobs         NUMBER;
        v_open_jobs          NUMBER;
        v_total_applications NUMBER;
        v_pending_apps       NUMBER;
        v_accepted_apps      NUMBER;
        v_rejected_apps      NUMBER;
        v_total_contracts    NUMBER;
        v_total_reviews      NUMBER;
    BEGIN
        CHECK_USER_ROLE(p_admin_user_id, 'ADMIN');

        SELECT COUNT(*) INTO v_total_users
        FROM USERS;

        SELECT COUNT(*) INTO v_active_users
        FROM USERS
        WHERE ACCOUNT_STATUS = 'ACTIVE';

        SELECT COUNT(*) INTO v_inactive_users
        FROM USERS
        WHERE ACCOUNT_STATUS = 'INACTIVE';

        SELECT COUNT(*) INTO v_total_parents
        FROM PARENTS;

        SELECT COUNT(*) INTO v_total_nannies
        FROM NANNIES;

        SELECT COUNT(*) INTO v_total_jobs
        FROM JOB_POSTINGS;

        SELECT COUNT(*) INTO v_open_jobs
        FROM JOB_POSTINGS
        WHERE JOB_STATUS = 'OPEN';

        SELECT COUNT(*) INTO v_total_applications
        FROM APPLICATIONS;

        SELECT COUNT(*) INTO v_pending_apps
        FROM APPLICATIONS
        WHERE APPLICATION_STATUS = 'PENDING';

        SELECT COUNT(*) INTO v_accepted_apps
        FROM APPLICATIONS
        WHERE APPLICATION_STATUS = 'ACCEPTED';

        SELECT COUNT(*) INTO v_rejected_apps
        FROM APPLICATIONS
        WHERE APPLICATION_STATUS = 'REJECTED';

        SELECT COUNT(*) INTO v_total_contracts
        FROM EMPLOYMENT_CONTRACTS;

        SELECT COUNT(*) INTO v_total_reviews
        FROM REVIEWS;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('       NANNYCONNECT SYSTEM REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE('USER ACCOUNTS');
        DBMS_OUTPUT.PUT_LINE('Total users: ' || v_total_users);
        DBMS_OUTPUT.PUT_LINE('Active users: ' || v_active_users);
        DBMS_OUTPUT.PUT_LINE('Inactive users: ' || v_inactive_users);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('REGISTERED USERS');
        DBMS_OUTPUT.PUT_LINE('Parents: ' || v_total_parents);
        DBMS_OUTPUT.PUT_LINE('Nannies: ' || v_total_nannies);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('JOB VACANCIES');
        DBMS_OUTPUT.PUT_LINE('Total vacancies: ' || v_total_jobs);
        DBMS_OUTPUT.PUT_LINE('Open vacancies: ' || v_open_jobs);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('JOB APPLICATIONS');
        DBMS_OUTPUT.PUT_LINE('Total applications: ' || v_total_applications);
        DBMS_OUTPUT.PUT_LINE('Pending applications: ' || v_pending_apps);
        DBMS_OUTPUT.PUT_LINE('Accepted applications: ' || v_accepted_apps);
        DBMS_OUTPUT.PUT_LINE('Rejected applications: ' || v_rejected_apps);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('EMPLOYMENT AND REVIEWS');
        DBMS_OUTPUT.PUT_LINE('Employment contracts: ' || v_total_contracts);
        DBMS_OUTPUT.PUT_LINE('Reviews: ' || v_total_reviews);

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('       END OF SYSTEM REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

    END ADMIN_SYSTEM_REPORT;


    ------------------------------------------------------------
    -- REQUIREMENT 8: ADMIN_RECRUITMENT_FORECAST
    -- Uses the Three-Month Moving Average method.
    ------------------------------------------------------------
    PROCEDURE ADMIN_RECRUITMENT_FORECAST(
        p_admin_user_id IN NUMBER
    ) IS
        v_month_1        NUMBER := 0;
        v_month_2        NUMBER := 0;
        v_month_3        NUMBER := 0;
        v_prediction     NUMBER;
        v_month_start    DATE;
        v_forecast_month DATE;
    BEGIN
        CHECK_USER_ROLE(p_admin_user_id, 'ADMIN');

        v_forecast_month := TRUNC(SYSDATE, 'MM');

        -- Most recent completed month
        v_month_start := ADD_MONTHS(v_forecast_month, -1);

        SELECT COUNT(*)
        INTO v_month_1
        FROM EMPLOYMENT_CONTRACTS
        WHERE START_DATE >= v_month_start
          AND START_DATE < ADD_MONTHS(v_month_start, 1);

        -- Second most recent completed month
        v_month_start := ADD_MONTHS(v_forecast_month, -2);

        SELECT COUNT(*)
        INTO v_month_2
        FROM EMPLOYMENT_CONTRACTS
        WHERE START_DATE >= v_month_start
          AND START_DATE < ADD_MONTHS(v_month_start, 1);

        -- Third most recent completed month
        v_month_start := ADD_MONTHS(v_forecast_month, -3);

        SELECT COUNT(*)
        INTO v_month_3
        FROM EMPLOYMENT_CONTRACTS
        WHERE START_DATE >= v_month_start
          AND START_DATE < ADD_MONTHS(v_month_start, 1);

        v_prediction :=
            ROUND((v_month_1 + v_month_2 + v_month_3) / 3, 2);

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('NANNYCONNECT RECRUITMENT FORECAST');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            'Recruitments in '
            || TO_CHAR(ADD_MONTHS(v_forecast_month, -1), 'Month YYYY')
            || ': ' || v_month_1
        );

        DBMS_OUTPUT.PUT_LINE(
            'Recruitments in '
            || TO_CHAR(ADD_MONTHS(v_forecast_month, -2), 'Month YYYY')
            || ': ' || v_month_2
        );

        DBMS_OUTPUT.PUT_LINE(
            'Recruitments in '
            || TO_CHAR(ADD_MONTHS(v_forecast_month, -3), 'Month YYYY')
            || ': ' || v_month_3
        );

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'Prediction method: Three-Month Moving Average'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Predicted successful recruitments for '
            || TO_CHAR(v_forecast_month, 'Month YYYY')
            || ': ' || ROUND(v_prediction)
        );

        DBMS_OUTPUT.PUT_LINE(
            'Unrounded prediction: ' || v_prediction
        );

        DBMS_OUTPUT.PUT_LINE('========================================');

    END ADMIN_RECRUITMENT_FORECAST;

END NANNY_BUSINESS_RULES;
/