ALTER TABLE SM_JOBS
ADD (
    SALARY_MIN NUMBER(12,2),
    SALARY_MAX NUMBER(12,2)
);


ALTER TABLE SM_JOBS
ADD CONSTRAINT CK_SM_JOB_SALARY_RANGE
CHECK (
    (SALARY_MIN IS NULL AND SALARY_MAX IS NULL)
    OR
    (
        SALARY_MIN IS NOT NULL
        AND SALARY_MAX IS NOT NULL
        AND SALARY_MIN >= 0
        AND SALARY_MAX >= SALARY_MIN
    )
);


CREATE OR REPLACE PACKAGE SM_RULES_PKG AS

    PROCEDURE ASSERT_PROFILE_COMPLETE(
        P_JOBSEEKER_ID IN NUMBER
    );

    PROCEDURE PUBLISH_JOB(
        P_JOB_ID IN NUMBER
    );

    PROCEDURE CLOSE_JOB(
        P_JOB_ID IN NUMBER
    );

    PROCEDURE APPLY_FOR_JOB(
        P_JOB_ID IN NUMBER
    );

END SM_RULES_PKG;
/

SHOW ERRORS PACKAGE SM_RULES_PKG;




CREATE OR REPLACE PACKAGE BODY SM_RULES_PKG AS

    FUNCTION GET_CURRENT_USER_ID
    RETURN NUMBER
    IS
        V_CLIENT_ID VARCHAR2(100);
    BEGIN
        V_CLIENT_ID := SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER');

        IF V_CLIENT_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20020,
                'No authenticated application user was identified.'
            );
        END IF;

        RETURN TO_NUMBER(V_CLIENT_ID);

    EXCEPTION
        WHEN VALUE_ERROR THEN
            RAISE_APPLICATION_ERROR(
                -20021,
                'Invalid authenticated user identifier.'
            );
    END GET_CURRENT_USER_ID;


    PROCEDURE ASSERT_PROFILE_COMPLETE(
        P_JOBSEEKER_ID IN NUMBER
    )
    IS
        V_USER_ID NUMBER;
        V_OWNER_ID NUMBER;
        V_PROFILE_STATUS VARCHAR2(1);
        V_EDUCATION VARCHAR2(100);
        V_SKILL_COUNT NUMBER;
    BEGIN
        SM_SECURITY_PKG.ASSERT_ROLE('JOBSEEKER');

        V_USER_ID := GET_CURRENT_USER_ID;

        SELECT USER_ID, PROFILE_COMPLETED, EDUCATION_LEVEL
        INTO V_OWNER_ID, V_PROFILE_STATUS, V_EDUCATION
        FROM SM_JOBSEEKERS
        WHERE JOBSEEKER_ID = P_JOBSEEKER_ID;

        IF V_OWNER_ID <> V_USER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20022,
                'You can only access your own jobseeker profile.'
            );
        END IF;

        IF V_PROFILE_STATUS <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                -20023,
                'Complete your jobseeker profile before continuing.'
            );
        END IF;

        IF V_EDUCATION IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20024,
                'Your education level is required.'
            );
        END IF;

        SELECT COUNT(*)
        INTO V_SKILL_COUNT
        FROM SM_SEEKER_SKILLS
        WHERE JOBSEEKER_ID = P_JOBSEEKER_ID;

        IF V_SKILL_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20025,
                'Add at least one skill to your profile before continuing.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20026,
                'Jobseeker profile was not found.'
            );
    END ASSERT_PROFILE_COMPLETE;


    PROCEDURE PUBLISH_JOB(
        P_JOB_ID IN NUMBER
    )
    IS
        V_USER_ID NUMBER;
        V_EMPLOYER_ID NUMBER;
        V_JOB_EMPLOYER_ID NUMBER;
        V_JOB_STATUS VARCHAR2(15);
        V_JOB_TITLE VARCHAR2(200);
        V_JOB_DESCRIPTION VARCHAR2(4000);
        V_EDUCATION_REQUIRED VARCHAR2(100);
        V_CLOSING_DATE DATE;
        V_SKILL_COUNT NUMBER;
    BEGIN
        SM_SECURITY_PKG.ASSERT_ROLE('EMPLOYER');

        V_USER_ID := GET_CURRENT_USER_ID;

        SELECT EMPLOYER_ID
        INTO V_EMPLOYER_ID
        FROM SM_EMPLOYERS
        WHERE USER_ID = V_USER_ID;

        SELECT EMPLOYER_ID,
               JOB_STATUS,
               JOB_TITLE,
               JOB_DESCRIPTION,
               EDUCATION_REQUIRED,
               CLOSING_DATE
        INTO V_JOB_EMPLOYER_ID,
             V_JOB_STATUS,
             V_JOB_TITLE,
             V_JOB_DESCRIPTION,
             V_EDUCATION_REQUIRED,
             V_CLOSING_DATE
        FROM SM_JOBS
        WHERE JOB_ID = P_JOB_ID;

        IF V_JOB_EMPLOYER_ID <> V_EMPLOYER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20027,
                'You can only publish vacancies owned by your company.'
            );
        END IF;

        IF V_JOB_STATUS <> 'DRAFT' THEN
            RAISE_APPLICATION_ERROR(
                -20028,
                'Only draft vacancies can be published.'
            );
        END IF;

        IF V_JOB_TITLE IS NULL
           OR TRIM(V_JOB_TITLE) IS NULL
           OR V_JOB_DESCRIPTION IS NULL
           OR TRIM(V_JOB_DESCRIPTION) IS NULL
           OR V_EDUCATION_REQUIRED IS NULL
           OR TRIM(V_EDUCATION_REQUIRED) IS NULL
        THEN
            RAISE_APPLICATION_ERROR(
                -20029,
                'Provide the job title, description and required qualifications.'
            );
        END IF;

        IF V_CLOSING_DATE IS NULL
           OR V_CLOSING_DATE < TRUNC(SYSDATE)
        THEN
            RAISE_APPLICATION_ERROR(
                -20030,
                'Provide a valid closing date that is today or later.'
            );
        END IF;

        SELECT COUNT(*)
        INTO V_SKILL_COUNT
        FROM SM_JOB_REQUIRED_SKILLS
        WHERE JOB_ID = P_JOB_ID
          AND IS_REQUIRED = 'Y';

        IF V_SKILL_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20031,
                'Add at least one required skill before publishing.'
            );
        END IF;

        UPDATE SM_JOBS
        SET JOB_STATUS = 'PUBLISHED',
            POSTED_DATE = SYSDATE
        WHERE JOB_ID = P_JOB_ID;

        DBMS_OUTPUT.PUT_LINE(
            'Vacancy ' || P_JOB_ID || ' has been published successfully.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20032,
                'Employer account or vacancy was not found.'
            );
    END PUBLISH_JOB;


    PROCEDURE CLOSE_JOB(
        P_JOB_ID IN NUMBER
    )
    IS
        V_USER_ID NUMBER;
        V_EMPLOYER_ID NUMBER;
        V_JOB_EMPLOYER_ID NUMBER;
        V_JOB_STATUS VARCHAR2(15);
    BEGIN
        SM_SECURITY_PKG.ASSERT_ROLE('EMPLOYER');

        V_USER_ID := GET_CURRENT_USER_ID;

        SELECT EMPLOYER_ID
        INTO V_EMPLOYER_ID
        FROM SM_EMPLOYERS
        WHERE USER_ID = V_USER_ID;

        SELECT EMPLOYER_ID, JOB_STATUS
        INTO V_JOB_EMPLOYER_ID, V_JOB_STATUS
        FROM SM_JOBS
        WHERE JOB_ID = P_JOB_ID;

        IF V_JOB_EMPLOYER_ID <> V_EMPLOYER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20033,
                'You can only close vacancies owned by your company.'
            );
        END IF;

        IF V_JOB_STATUS NOT IN ('DRAFT', 'PUBLISHED') THEN
            RAISE_APPLICATION_ERROR(
                -20034,
                'This vacancy cannot be closed in its current status.'
            );
        END IF;

        UPDATE SM_JOBS
        SET JOB_STATUS = 'CLOSED'
        WHERE JOB_ID = P_JOB_ID;

        DBMS_OUTPUT.PUT_LINE(
            'Vacancy ' || P_JOB_ID || ' has been closed successfully.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20035,
                'Employer account or vacancy was not found.'
            );
    END CLOSE_JOB;


    PROCEDURE APPLY_FOR_JOB(
        P_JOB_ID IN NUMBER
    )
    IS
        V_USER_ID NUMBER;
        V_JOBSEEKER_ID NUMBER;
        V_JOB_STATUS VARCHAR2(15);
        V_CLOSING_DATE DATE;
    BEGIN
        SM_SECURITY_PKG.ASSERT_ROLE('JOBSEEKER');

        V_USER_ID := GET_CURRENT_USER_ID;

        SELECT JOBSEEKER_ID
        INTO V_JOBSEEKER_ID
        FROM SM_JOBSEEKERS
        WHERE USER_ID = V_USER_ID;

        ASSERT_PROFILE_COMPLETE(V_JOBSEEKER_ID);

        SELECT JOB_STATUS, CLOSING_DATE
        INTO V_JOB_STATUS, V_CLOSING_DATE
        FROM SM_JOBS
        WHERE JOB_ID = P_JOB_ID;

        IF V_JOB_STATUS <> 'PUBLISHED' THEN
            RAISE_APPLICATION_ERROR(
                -20036,
                'Applications are accepted only for published vacancies.'
            );
        END IF;

        IF V_CLOSING_DATE IS NULL
           OR V_CLOSING_DATE < TRUNC(SYSDATE)
        THEN
            RAISE_APPLICATION_ERROR(
                -20037,
                'The application period for this vacancy has ended.'
            );
        END IF;

        INSERT INTO SM_APPLICATIONS (
            JOB_ID,
            JOBSEEKER_ID,
            APPLICATION_DATE,
            APPLICATION_STATUS
        )
        VALUES (
            P_JOB_ID,
            V_JOBSEEKER_ID,
            SYSDATE,
            'SUBMITTED'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Your application for vacancy ' || P_JOB_ID ||
            ' was submitted successfully.'
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20038,
                'You have already applied for this vacancy.'
            );

        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20039,
                'Jobseeker profile or vacancy was not found.'
            );
    END APPLY_FOR_JOB;

END SM_RULES_PKG;
/

SHOW ERRORS PACKAGE BODY SM_RULES_PKG;

CREATE OR REPLACE PACKAGE SM_MATCHING_PKG AS

    PROCEDURE CALCULATE_MATCH(
        P_JOBSEEKER_ID IN NUMBER,
        P_JOB_ID       IN NUMBER
    );

END SM_MATCHING_PKG;
/

SHOW ERRORS PACKAGE SM_MATCHING_PKG;




CREATE OR REPLACE PACKAGE BODY SM_MATCHING_PKG AS

    PROCEDURE CALCULATE_MATCH(
        P_JOBSEEKER_ID IN NUMBER,
        P_JOB_ID       IN NUMBER
    )
    IS
        V_EDUCATION_LEVEL       SM_JOBSEEKERS.EDUCATION_LEVEL%TYPE;
        V_YEARS_EXPERIENCE      NUMBER;
        V_EDUCATION_REQUIRED   SM_JOBS.EDUCATION_REQUIRED%TYPE;
        V_EXPERIENCE_REQUIRED  NUMBER;
        V_JOB_STATUS           SM_JOBS.JOB_STATUS%TYPE;
        V_CLOSING_DATE         SM_JOBS.CLOSING_DATE%TYPE;

        V_REQUIRED_TOTAL       NUMBER;
        V_REQUIRED_MATCHED     NUMBER;
        V_PREFERRED_TOTAL      NUMBER;
        V_PREFERRED_MATCHED    NUMBER;

        V_REQUIRED_SCORE       NUMBER;
        V_EDUCATION_SCORE      NUMBER;
        V_EXPERIENCE_SCORE     NUMBER;
        V_PREFERRED_SCORE      NUMBER;
        V_TOTAL_SCORE          NUMBER;

        V_MATCH_ID             NUMBER;
        V_GAP_COUNT            NUMBER;
    BEGIN
        -- Check the authenticated jobseeker and profile
        SM_RULES_PKG.ASSERT_PROFILE_COMPLETE(P_JOBSEEKER_ID);

        -- Get jobseeker information
        SELECT EDUCATION_LEVEL, YEARS_EXPERIENCE
        INTO V_EDUCATION_LEVEL, V_YEARS_EXPERIENCE
        FROM SM_JOBSEEKERS
        WHERE JOBSEEKER_ID = P_JOBSEEKER_ID;

        -- Get vacancy requirements
        SELECT EDUCATION_REQUIRED,
               EXPERIENCE_REQUIRED,
               JOB_STATUS,
               CLOSING_DATE
        INTO V_EDUCATION_REQUIRED,
             V_EXPERIENCE_REQUIRED,
             V_JOB_STATUS,
             V_CLOSING_DATE
        FROM SM_JOBS
        WHERE JOB_ID = P_JOB_ID;

        IF V_JOB_STATUS <> 'PUBLISHED' THEN
            RAISE_APPLICATION_ERROR(
                -20050,
                'Matching is available only for published vacancies.'
            );
        END IF;

        IF V_CLOSING_DATE IS NULL
           OR V_CLOSING_DATE < TRUNC(SYSDATE)
        THEN
            RAISE_APPLICATION_ERROR(
                -20051,
                'This vacancy is no longer accepting applications.'
            );
        END IF;

        -- Count required skills
        SELECT COUNT(*)
        INTO V_REQUIRED_TOTAL
        FROM SM_JOB_REQUIRED_SKILLS
        WHERE JOB_ID = P_JOB_ID
          AND IS_REQUIRED = 'Y';

        IF V_REQUIRED_TOTAL = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20052,
                'This vacancy has no required skills configured.'
            );
        END IF;

        -- Count required skills possessed by the jobseeker
        SELECT COUNT(*)
        INTO V_REQUIRED_MATCHED
        FROM SM_JOB_REQUIRED_SKILLS J
        JOIN SM_SEEKER_SKILLS S
          ON S.SKILL_ID = J.SKILL_ID
        WHERE J.JOB_ID = P_JOB_ID
          AND J.IS_REQUIRED = 'Y'
          AND S.JOBSEEKER_ID = P_JOBSEEKER_ID;

        -- Calculate required skills score (50%)
        V_REQUIRED_SCORE :=
            ROUND((V_REQUIRED_MATCHED / V_REQUIRED_TOTAL) * 50, 2);

        -- Calculate education score (20%)
        IF V_EDUCATION_REQUIRED IS NULL
           OR UPPER(TRIM(V_EDUCATION_LEVEL)) =
              UPPER(TRIM(V_EDUCATION_REQUIRED))
        THEN
            V_EDUCATION_SCORE := 20;
        ELSE
            V_EDUCATION_SCORE := 0;
        END IF;

        -- Calculate experience score (20%)
        IF NVL(V_EXPERIENCE_REQUIRED, 0) = 0 THEN
            V_EXPERIENCE_SCORE := 20;
        ELSE
            V_EXPERIENCE_SCORE :=
                ROUND(
                    LEAST(
                        NVL(V_YEARS_EXPERIENCE, 0) /
                        V_EXPERIENCE_REQUIRED,
                        1
                    ) * 20,
                    2
                );
        END IF;

        -- Count preferred skills
        SELECT COUNT(*)
        INTO V_PREFERRED_TOTAL
        FROM SM_JOB_REQUIRED_SKILLS
        WHERE JOB_ID = P_JOB_ID
          AND IS_REQUIRED = 'N';

        SELECT COUNT(*)
        INTO V_PREFERRED_MATCHED
        FROM SM_JOB_REQUIRED_SKILLS J
        JOIN SM_SEEKER_SKILLS S
          ON S.SKILL_ID = J.SKILL_ID
        WHERE J.JOB_ID = P_JOB_ID
          AND J.IS_REQUIRED = 'N'
          AND S.JOBSEEKER_ID = P_JOBSEEKER_ID;

        -- Calculate preferred skills score (10%)
        IF V_PREFERRED_TOTAL = 0 THEN
            V_PREFERRED_SCORE := 10;
        ELSE
            V_PREFERRED_SCORE :=
                ROUND(
                    (V_PREFERRED_MATCHED / V_PREFERRED_TOTAL) * 10,
                    2
                );
        END IF;

        -- Calculate final score
        V_TOTAL_SCORE := ROUND(
            V_REQUIRED_SCORE +
            V_EDUCATION_SCORE +
            V_EXPERIENCE_SCORE +
            V_PREFERRED_SCORE,
            2
        );

        -- Update existing result or insert a new result
        UPDATE SM_MATCH_RESULTS
        SET REQUIRED_SKILL_SCORE = V_REQUIRED_SCORE,
            EDUCATION_SCORE = V_EDUCATION_SCORE,
            EXPERIENCE_SCORE = V_EXPERIENCE_SCORE,
            PREFERRED_SKILL_SCORE = V_PREFERRED_SCORE,
            TOTAL_MATCH_SCORE = V_TOTAL_SCORE,
            MATCH_DATE = SYSTIMESTAMP
        WHERE JOBSEEKER_ID = P_JOBSEEKER_ID
          AND JOB_ID = P_JOB_ID;

        IF SQL%ROWCOUNT = 0 THEN
            INSERT INTO SM_MATCH_RESULTS (
                JOBSEEKER_ID,
                JOB_ID,
                REQUIRED_SKILL_SCORE,
                EDUCATION_SCORE,
                EXPERIENCE_SCORE,
                PREFERRED_SKILL_SCORE,
                TOTAL_MATCH_SCORE,
                MATCH_DATE
            )
            VALUES (
                P_JOBSEEKER_ID,
                P_JOB_ID,
                V_REQUIRED_SCORE,
                V_EDUCATION_SCORE,
                V_EXPERIENCE_SCORE,
                V_PREFERRED_SCORE,
                V_TOTAL_SCORE,
                SYSTIMESTAMP
            )
            RETURNING MATCH_ID INTO V_MATCH_ID;
        ELSE
            SELECT MATCH_ID
            INTO V_MATCH_ID
            FROM SM_MATCH_RESULTS
            WHERE JOBSEEKER_ID = P_JOBSEEKER_ID
              AND JOB_ID = P_JOB_ID;
        END IF;

        -- Remove obsolete gaps if a skill is no longer required
        -- or the jobseeker has acquired that skill.
        DELETE FROM SM_SKILLS_GAP G
        WHERE G.MATCH_ID = V_MATCH_ID
          AND (
              NOT EXISTS (
                  SELECT 1
                  FROM SM_JOB_REQUIRED_SKILLS J
                  WHERE J.JOB_ID = P_JOB_ID
                    AND J.SKILL_ID = G.SKILL_ID
                    AND J.IS_REQUIRED = 'Y'
              )
              OR EXISTS (
                  SELECT 1
                  FROM SM_SEEKER_SKILLS S
                  WHERE S.JOBSEEKER_ID = P_JOBSEEKER_ID
                    AND S.SKILL_ID = G.SKILL_ID
              )
          );

        -- Insert missing required skills or update their descriptions
        MERGE INTO SM_SKILLS_GAP G
        USING (
            SELECT J.SKILL_ID, K.SKILL_NAME
            FROM SM_JOB_REQUIRED_SKILLS J
            JOIN SM_SKILLS K
              ON K.SKILL_ID = J.SKILL_ID
            WHERE J.JOB_ID = P_JOB_ID
              AND J.IS_REQUIRED = 'Y'
              AND NOT EXISTS (
                  SELECT 1
                  FROM SM_SEEKER_SKILLS S
                  WHERE S.JOBSEEKER_ID = P_JOBSEEKER_ID
                    AND S.SKILL_ID = J.SKILL_ID
              )
        ) M
        ON (
            G.MATCH_ID = V_MATCH_ID
            AND G.SKILL_ID = M.SKILL_ID
        )
     WHEN MATCHED THEN
    UPDATE SET
        GAP_DESCRIPTION =
            'Required skill not listed in your profile: ' ||
            M.SKILL_NAME
        WHEN NOT MATCHED THEN
            INSERT (
                MATCH_ID,
                SKILL_ID,
                GAP_DESCRIPTION,
                GAP_STATUS
            )
            VALUES (
                V_MATCH_ID,
                M.SKILL_ID,
                'Required skill not listed in your profile: ' ||
                    M.SKILL_NAME,
                'IDENTIFIED'
            );

        -- Count identified skill gaps
        SELECT COUNT(*)
        INTO V_GAP_COUNT
        FROM SM_SKILLS_GAP
        WHERE MATCH_ID = V_MATCH_ID;

        -- Display matching result
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('SKILLMATCH JOB MATCHING RESULT');
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('Jobseeker ID: ' || P_JOBSEEKER_ID);
        DBMS_OUTPUT.PUT_LINE('Vacancy ID: ' || P_JOB_ID);
        DBMS_OUTPUT.PUT_LINE(
            'Required skills score: ' || V_REQUIRED_SCORE || '/50'
        );
        DBMS_OUTPUT.PUT_LINE(
            'Education score: ' || V_EDUCATION_SCORE || '/20'
        );
        DBMS_OUTPUT.PUT_LINE(
            'Experience score: ' || V_EXPERIENCE_SCORE || '/20'
        );
        DBMS_OUTPUT.PUT_LINE(
            'Preferred skills score: ' || V_PREFERRED_SCORE || '/10'
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'TOTAL MATCH SCORE: ' || V_TOTAL_SCORE || '/100'
        );
        DBMS_OUTPUT.PUT_LINE(
            'Missing required skills: ' || V_GAP_COUNT
        );
        DBMS_OUTPUT.PUT_LINE('====================================');

    END CALCULATE_MATCH;

END SM_MATCHING_PKG;
/

SHOW ERRORS PACKAGE BODY SM_MATCHING_PKG;



SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'SM_RULES_PKG',
    'SM_MATCHING_PKG'
)
ORDER BY OBJECT_NAME, OBJECT_TYPE;
