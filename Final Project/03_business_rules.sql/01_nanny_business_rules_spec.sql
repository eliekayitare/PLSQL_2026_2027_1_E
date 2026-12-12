CREATE OR REPLACE PACKAGE NANNY_BUSINESS_RULES AS

    PROCEDURE POST_JOB(
        p_parent_user_id IN NUMBER,
        p_job_title IN VARCHAR2,
        p_job_description IN VARCHAR2,
        p_location IN VARCHAR2,
        p_salary IN NUMBER,
        p_start_date IN DATE,
        p_end_date IN DATE
    );

    PROCEDURE APPLY_FOR_JOB(
        p_nanny_user_id IN NUMBER,
        p_job_id IN NUMBER
    );

    PROCEDURE UPDATE_OWN_JOB(
        p_parent_user_id IN NUMBER,
        p_job_id IN NUMBER,
        p_job_title IN VARCHAR2,
        p_job_description IN VARCHAR2,
        p_location IN VARCHAR2,
        p_salary IN NUMBER,
        p_start_date IN DATE,
        p_end_date IN DATE
    );

    PROCEDURE CLOSE_OWN_JOB(
        p_parent_user_id IN NUMBER,
        p_job_id IN NUMBER
    );

    PROCEDURE REVIEW_APPLICATION(
        p_parent_user_id IN NUMBER,
        p_application_id IN NUMBER,
        p_review_status IN VARCHAR2
    );

    PROCEDURE ADMIN_SET_ACCOUNT_STATUS(
        p_admin_user_id IN NUMBER,
        p_target_user_id IN NUMBER,
        p_new_status IN VARCHAR2
    );

    PROCEDURE ADMIN_SYSTEM_REPORT(
        p_admin_user_id IN NUMBER
    );

    PROCEDURE ADMIN_RECRUITMENT_FORECAST(
        p_admin_user_id IN NUMBER
    );

END NANNY_BUSINESS_RULES;
/