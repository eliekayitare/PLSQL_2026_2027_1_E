
CREATE OR REPLACE PACKAGE NANNY_BUSINESS_RULES AS

    -- BR1: Parent must be registered before posting a vacancy.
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
    );

    -- BR2, BR3 and BR5:
    -- Nanny must have an approved profile, be available,
    -- apply to an open vacancy and must not apply twice.
    PROCEDURE APPLY_FOR_JOB(
        p_user_id          IN NUMBER,
        p_job_id           IN NUMBER,
        p_cover_letter     IN VARCHAR2,
        p_proposed_salary  IN NUMBER,
        p_application_id   OUT NUMBER
    );

    -- BR4: Parent can update only their own vacancy.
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
    );

    -- BR4: Parent can close only their own vacancy.
    PROCEDURE CLOSE_OWN_JOB(
        p_user_id IN NUMBER,
        p_job_id  IN NUMBER
    );

    -- BR6 and BR7:
    -- Only the parent who owns the vacancy can review applications.
    -- Decisions are ACCEPTED or REJECTED.
    PROCEDURE REVIEW_APPLICATION(
        p_user_id         IN NUMBER,
        p_application_id  IN NUMBER,
        p_decision        IN VARCHAR2
    );

    -- BR8: Administrator account management.
    PROCEDURE ADMIN_SET_ACCOUNT_STATUS(
        p_admin_user_id   IN NUMBER,
        p_target_user_id  IN NUMBER,
        p_new_status      IN VARCHAR2
    );

    -- BR8: Administrator access to overall system reports.
    PROCEDURE ADMIN_SYSTEM_REPORT(
        p_admin_user_id IN NUMBER
    );

END NANNY_BUSINESS_RULES;
/
