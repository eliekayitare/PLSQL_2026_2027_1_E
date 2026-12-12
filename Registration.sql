
-- SkillMatch Rwanda
-- Safe ID sequences for registration.


DECLARE
    v_start NUMBER;
    v_count NUMBER;
BEGIN
    -- User IDs
    SELECT COUNT(*) INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'SM_USERS_SEQ';

    IF v_count = 0 THEN
        SELECT NVL(MAX(USER_ID), 0) + 1
        INTO v_start
        FROM SM_USERS;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE SM_USERS_SEQ START WITH '
            || v_start || ' INCREMENT BY 1 NOCACHE NOCYCLE';
    END IF;

    -- Jobseeker profile IDs
    SELECT COUNT(*) INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'SM_JOBSEEKERS_SEQ';

    IF v_count = 0 THEN
        SELECT NVL(MAX(JOBSEEKER_ID), 0) + 1
        INTO v_start
        FROM SM_JOBSEEKERS;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE SM_JOBSEEKERS_SEQ START WITH '
            || v_start || ' INCREMENT BY 1 NOCACHE NOCYCLE';
    END IF;

    -- Employer profile IDs
    SELECT COUNT(*) INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'SM_EMPLOYERS_SEQ';

    IF v_count = 0 THEN
        SELECT NVL(MAX(EMPLOYER_ID), 0) + 1
        INTO v_start
        FROM SM_EMPLOYERS;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE SM_EMPLOYERS_SEQ START WITH '
            || v_start || ' INCREMENT BY 1 NOCACHE NOCYCLE';
    END IF;
END;
/

-- Verify the sequences
SELECT SEQUENCE_NAME, LAST_NUMBER
FROM USER_SEQUENCES
WHERE SEQUENCE_NAME IN (
    'SM_USERS_SEQ',
    'SM_JOBSEEKERS_SEQ',
    'SM_EMPLOYERS_SEQ'
)
ORDER BY SEQUENCE_NAME;




SELECT
    TABLE_NAME,
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    STATUS
FROM USER_CONSTRAINTS
WHERE TABLE_NAME IN ('SM_JOBSEEKERS', 'SM_EMPLOYERS')
ORDER BY TABLE_NAME, CONSTRAINT_TYPE;





-- =========================================================
-- SKILLMATCH RWANDA
-- REGISTRATION PACKAGE
-- =========================================================

CREATE OR REPLACE PACKAGE SM_REGISTRATION_PKG AS

    PROCEDURE REGISTER_ACCOUNT(
        P_FULL_NAME     IN VARCHAR2,
        P_EMAIL         IN VARCHAR2,
        P_PASSWORD_HASH IN VARCHAR2,
        P_PHONE_NUMBER  IN VARCHAR2,
        P_ROLE_NAME     IN VARCHAR2,
        P_COMPANY_NAME  IN VARCHAR2,
        P_USER_ID       OUT NUMBER
    );

END SM_REGISTRATION_PKG;
/

CREATE OR REPLACE PACKAGE BODY SM_REGISTRATION_PKG AS

    PROCEDURE REGISTER_ACCOUNT(
        P_FULL_NAME     IN VARCHAR2,
        P_EMAIL         IN VARCHAR2,
        P_PASSWORD_HASH IN VARCHAR2,
        P_PHONE_NUMBER  IN VARCHAR2,
        P_ROLE_NAME     IN VARCHAR2,
        P_COMPANY_NAME  IN VARCHAR2,
        P_USER_ID       OUT NUMBER
    )
    IS
        V_ROLE_ID NUMBER;
        V_ROLE_NAME VARCHAR2(30);
    BEGIN
        SAVEPOINT REGISTRATION_START;

        -- Validate required information
        IF TRIM(P_FULL_NAME) IS NULL
           OR TRIM(P_EMAIL) IS NULL
           OR TRIM(P_PASSWORD_HASH) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20050,
                'Name, email and password hash are required.'
            );
        END IF;

        IF LENGTH(P_PASSWORD_HASH) > 255 THEN
            RAISE_APPLICATION_ERROR(
                -20051,
                'Password hash is too long.'
            );
        END IF;

        -- Only public registration roles are permitted
        V_ROLE_NAME := UPPER(TRIM(P_ROLE_NAME));

        IF V_ROLE_NAME NOT IN ('JOBSEEKER', 'EMPLOYER') THEN
            RAISE_APPLICATION_ERROR(
                -20052,
                'Registration is only available for jobseekers and employers.'
            );
        END IF;

        -- Employers must provide a company name
        IF V_ROLE_NAME = 'EMPLOYER'
           AND TRIM(P_COMPANY_NAME) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20053,
                'Company name is required for employer registration.'
            );
        END IF;

        -- Find the permitted role ID
        SELECT ROLE_ID
        INTO V_ROLE_ID
        FROM SM_ROLES
        WHERE UPPER(ROLE_NAME) = V_ROLE_NAME;

        -- Generate a new user ID
        P_USER_ID := SM_USERS_SEQ.NEXTVAL;

        -- Create the account
        INSERT INTO SM_USERS (
            USER_ID,
            ROLE_ID,
            FULL_NAME,
            EMAIL,
            PASSWORD_HASH,
            PHONE_NUMBER,
            ACCOUNT_STATUS,
            CREATED_AT
        )
        VALUES (
            P_USER_ID,
            V_ROLE_ID,
            TRIM(P_FULL_NAME),
            LOWER(TRIM(P_EMAIL)),
            P_PASSWORD_HASH,
            TRIM(P_PHONE_NUMBER),
            'ACTIVE',
            SYSTIMESTAMP
        );

        -- Create the matching profile
        IF V_ROLE_NAME = 'JOBSEEKER' THEN

            INSERT INTO SM_JOBSEEKERS (
                JOBSEEKER_ID,
                USER_ID,
                PROFILE_COMPLETED
            )
            VALUES (
                SM_JOBSEEKERS_SEQ.NEXTVAL,
                P_USER_ID,
                'N'
            );

        ELSE

            INSERT INTO SM_EMPLOYERS (
                EMPLOYER_ID,
                USER_ID,
                COMPANY_NAME
            )
            VALUES (
                SM_EMPLOYERS_SEQ.NEXTVAL,
                P_USER_ID,
                TRIM(P_COMPANY_NAME)
            );

        END IF;

        -- The Flask application controls COMMIT.
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO REGISTRATION_START;
            RAISE_APPLICATION_ERROR(
                -20054,
                'The selected account role was not found.'
            );

        WHEN TOO_MANY_ROWS THEN
            ROLLBACK TO REGISTRATION_START;
            RAISE_APPLICATION_ERROR(
                -20055,
                'Duplicate role definitions were found.'
            );

        WHEN OTHERS THEN
            ROLLBACK TO REGISTRATION_START;
            RAISE;
    END REGISTER_ACCOUNT;

END SM_REGISTRATION_PKG;
/

SHOW ERRORS PACKAGE SM_REGISTRATION_PKG
SHOW ERRORS PACKAGE BODY SM_REGISTRATION_PKG




-- TESTING:

SELECT ROLE_ID, ROLE_NAME
FROM SM_ROLES
ORDER BY ROLE_ID;


DESC SM_USERS;


SELECT
    COLUMN_NAME,
    IDENTITY_COLUMN
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'SM_USERS'
  AND COLUMN_NAME = 'USER_ID';

SELECT
    CONSTRAINT_NAME,
    SEARCH_CONDITION
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'SM_USERS'
  AND CONSTRAINT_TYPE = 'C';
  
  
  SELECT
    TRIGGER_NAME,
    TRIGGERING_EVENT,
    STATUS
FROM USER_TRIGGERS
WHERE TABLE_NAME = 'SM_USERS';

SELECT OBJECT_NAME
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'SEQUENCE'
ORDER BY OBJECT_NAME;


SELECT USER_ID, FULL_NAME, EMAIL, ROLE_ID
FROM SM_USERS
WHERE LOWER(EMAIL) = LOWER('clinton@gmail.com');




INSERT INTO SM_USERS (
    USER_ID,
    ROLE_ID,
    FULL_NAME,
    EMAIL,
    PASSWORD_HASH,
    ACCOUNT_STATUS,
    CREATED_AT
)
VALUES (
    SM_USERS_SEQ.NEXTVAL,
    3,
    'Clinton',
    'clinton@gmail.com',
    'scrypt:32768:8:1$OKAJCAmwlscYmeHc$093aadffeddf25e76b3b01cc87a15b8998ef70f8e4bd6f1b13c69911d746252682171e51272e7b2ec8bc96b1357660bbbc0a8398b4d227f37ce08926a7c00e26',
    'ACTIVE',
    SYSTIMESTAMP
);

COMMIT;



UPDATE SM_USERS
SET PASSWORD_HASH = 'scrypt:32768:8:1$hNLvvtHFygrau5n3$34a0c8628702d86bcdaf5e0c73ee3dd2849b6f2768873c814702e62746756dc5e1163dbf7b30ca66a4f893154af41dbcf8a67a89452d949787a324570681233c'
WHERE LOWER(EMAIL) = 'clinton@gmail.com';

COMMIT;


SELECT USER_ID, FULL_NAME, EMAIL, ROLE_ID, ACCOUNT_STATUS
FROM SM_USERS
WHERE LOWER(EMAIL) = 'clinton@gmail.com';




SELECT
    EMPLOYMENT_STATUS,
    RECORD_COUNT
FROM VW_SM_EMPLOYMENT_ANALYSIS
ORDER BY EMPLOYMENT_STATUS;


SELECT
    EDUCATION_LEVEL,
    RECORD_COUNT
FROM VW_SM_EDUCATION_ANALYSIS
ORDER BY EDUCATION_LEVEL;


SELECT COLUMN_NAME, DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'SM_LFS_RECORDS'
ORDER BY COLUMN_ID;


SELECT
    EMPLOYMENT_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM SM_LFS_RECORDS
GROUP BY EMPLOYMENT_STATUS
ORDER BY EMPLOYMENT_STATUS;



SELECT
    EDUCATION_LEVEL,
    COUNT(*) AS TOTAL_RECORDS
FROM SM_LFS_RECORDS
GROUP BY EDUCATION_LEVEL
ORDER BY EDUCATION_LEVEL;


SELECT
    SKILL_ID,
    COUNT(*) AS TOTAL_GAPS
FROM SM_SKILLS_GAP
GROUP BY SKILL_ID;