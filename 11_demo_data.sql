-- ============================================================
-- SKILLMATCH RWANDA
-- 11_DEMO_DATA.SQL
-- Creates one demonstration jobseeker, employer, vacancy,
-- skills and matching result.
--
-- Run once only. The script commits the demo records.
-- Do not run if the demo accounts/job already exist.
-- The password strings are placeholders, not usable login hashes.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_seeker_user_id NUMBER;
    v_employer_user_id NUMBER;
    v_seeker_id NUMBER;
    v_employer_id NUMBER;
    v_job_id NUMBER;

    v_python_id NUMBER;
    v_sql_id NUMBER;
    v_analysis_id NUMBER;
    v_communication_id NUMBER;
BEGIN
    -- Generate unused user IDs because SM_USERS is not an identity table.
    SELECT NVL(MAX(USER_ID), 90000) + 1
    INTO v_seeker_user_id
    FROM SM_USERS;

    v_employer_user_id := v_seeker_user_id + 1;

    -- Create demonstration accounts.
    INSERT INTO SM_USERS
        (USER_ID, ROLE_ID, FULL_NAME, EMAIL, PASSWORD_HASH, ACCOUNT_STATUS)
    VALUES
        (v_seeker_user_id, 1, 'Demo Jobseeker',
         'demo.jobseeker@skillmatch.rw', 'DEMO_HASH_SEEKER', 'ACTIVE');

    INSERT INTO SM_USERS
        (USER_ID, ROLE_ID, FULL_NAME, EMAIL, PASSWORD_HASH, ACCOUNT_STATUS)
    VALUES
        (v_employer_user_id, 2, 'Demo Employer',
         'demo.employer@skillmatch.rw', 'DEMO_HASH_EMPLOYER', 'ACTIVE');

    -- Create employer profile.
    INSERT INTO SM_EMPLOYERS
        (USER_ID, COMPANY_NAME, INDUSTRY, COMPANY_LOCATION,
         COMPANY_DESCRIPTION)
    VALUES
        (v_employer_user_id, 'Rwanda Digital Solutions',
         'Information Technology', 'Kigali',
         'Demonstration company for the SkillMatch Rwanda project.')
    RETURNING EMPLOYER_ID INTO v_employer_id;

    -- Create completed jobseeker profile.
    INSERT INTO SM_JOBSEEKERS
        (USER_ID, EDUCATION_LEVEL, YEARS_EXPERIENCE, LOCATION,
         PROFILE_SUMMARY, PROFILE_COMPLETED)
    VALUES
        (v_seeker_user_id, 'Bachelor', 2, 'Kigali',
         'Demonstration jobseeker with programming and data analysis skills.',
         'Y')
    RETURNING JOBSEEKER_ID INTO v_seeker_id;

    -- Create skills.
    INSERT INTO SM_SKILLS (SKILL_NAME, SKILL_CATEGORY, SKILL_DESCRIPTION)
    VALUES ('Python', 'Technical', 'Programming and scripting.')
    RETURNING SKILL_ID INTO v_python_id;

    INSERT INTO SM_SKILLS (SKILL_NAME, SKILL_CATEGORY, SKILL_DESCRIPTION)
    VALUES ('SQL', 'Technical', 'Database querying and management.')
    RETURNING SKILL_ID INTO v_sql_id;

    INSERT INTO SM_SKILLS (SKILL_NAME, SKILL_CATEGORY, SKILL_DESCRIPTION)
    VALUES ('Data Analysis', 'Technical', 'Interpreting and analysing data.')
    RETURNING SKILL_ID INTO v_analysis_id;

    INSERT INTO SM_SKILLS (SKILL_NAME, SKILL_CATEGORY, SKILL_DESCRIPTION)
    VALUES ('Communication', 'Soft Skill', 'Professional communication.')
    RETURNING SKILL_ID INTO v_communication_id;

    -- Create the vacancy.
    INSERT INTO SM_JOBS
        (EMPLOYER_ID, JOB_TITLE, JOB_DESCRIPTION, EDUCATION_REQUIRED,
         EXPERIENCE_REQUIRED, LOCATION, EMPLOYMENT_TYPE, POSTED_DATE,
         CLOSING_DATE, JOB_STATUS, SALARY_MIN, SALARY_MAX)
    VALUES
        (v_employer_id, 'Junior Data Analyst',
         'Analyse datasets, prepare reports and support business decisions.',
         'Bachelor', 3, 'Kigali', 'FULL_TIME', SYSDATE,
         SYSDATE + 30, 'PUBLISHED', 350000, 600000)
    RETURNING JOB_ID INTO v_job_id;

    -- Required skills: Python and SQL.
    INSERT INTO SM_JOB_REQUIRED_SKILLS (JOB_ID, SKILL_ID, IS_REQUIRED)
    VALUES (v_job_id, v_python_id, 'Y');

    INSERT INTO SM_JOB_REQUIRED_SKILLS (JOB_ID, SKILL_ID, IS_REQUIRED)
    VALUES (v_job_id, v_sql_id, 'Y');

    -- Preferred skills: Data Analysis and Communication.
    INSERT INTO SM_JOB_REQUIRED_SKILLS (JOB_ID, SKILL_ID, IS_REQUIRED)
    VALUES (v_job_id, v_analysis_id, 'N');

    INSERT INTO SM_JOB_REQUIRED_SKILLS (JOB_ID, SKILL_ID, IS_REQUIRED)
    VALUES (v_job_id, v_communication_id, 'N');

    -- Skills already possessed by the jobseeker.
    INSERT INTO SM_SEEKER_SKILLS
        (JOBSEEKER_ID, SKILL_ID, PROFICIENCY_LEVEL, YEARS_USED)
    VALUES (v_seeker_id, v_python_id, 'INTERMEDIATE', 2);

    INSERT INTO SM_SEEKER_SKILLS
        (JOBSEEKER_ID, SKILL_ID, PROFICIENCY_LEVEL, YEARS_USED)
    VALUES (v_seeker_id, v_analysis_id, 'INTERMEDIATE', 1);

    -- Training for the missing SQL skill.
    INSERT INTO SM_TRAINING
        (SKILL_ID, TRAINING_TITLE, PROVIDER,
         TRAINING_DESCRIPTION, TRAINING_LEVEL)
    VALUES
        (v_sql_id, 'Introduction to SQL and Databases',
         'Sample Training Provider',
         'Learn SQL queries, filtering, joins and database fundamentals.',
         'BEGINNER');

    -- Authenticate the demonstration jobseeker for the matching package.
    DBMS_SESSION.SET_IDENTIFIER(TO_CHAR(v_seeker_user_id));

    -- Calculate and store the job match and skills gaps.
    SM_MATCHING_PKG.CALCULATE_MATCH(v_seeker_id, v_job_id);

    DBMS_SESSION.CLEAR_IDENTIFIER;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('DEMONSTRATION DATA CREATED');
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('Jobseeker User ID: ' || v_seeker_user_id);
    DBMS_OUTPUT.PUT_LINE('Employer User ID: ' || v_employer_user_id);
    DBMS_OUTPUT.PUT_LINE('Jobseeker ID: ' || v_seeker_id);
    DBMS_OUTPUT.PUT_LINE('Employer ID: ' || v_employer_id);
    DBMS_OUTPUT.PUT_LINE('Job ID: ' || v_job_id);
    DBMS_OUTPUT.PUT_LINE('====================================');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_SESSION.CLEAR_IDENTIFIER;
        DBMS_OUTPUT.PUT_LINE('DEMONSTRATION SETUP FAILED: ' || SQLERRM);
        RAISE;
END;
/
