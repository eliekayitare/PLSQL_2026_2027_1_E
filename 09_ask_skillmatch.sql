
-- ============================================
-- SKILLMATCH RWANDA
-- ASK SKILLMATCH - PACKAGE SPECIFICATION
-- ============================================

CREATE OR REPLACE PACKAGE SM_ASK_PKG AS

    PROCEDURE ASK(
        P_QUESTION IN VARCHAR2,
        P_ANSWER OUT CLOB
    );

END SM_ASK_PKG;
/


-- ============================================
-- SKILLMATCH RWANDA
-- ASK SKILLMATCH - PACKAGE BODY
-- Read-only question answering
-- ============================================


CREATE OR REPLACE PACKAGE BODY SM_ASK_PKG AS

    PROCEDURE ASK(
        P_QUESTION IN VARCHAR2,
        P_ANSWER OUT CLOB
    )
    IS
        V_QUESTION VARCHAR2(4000);

        V_JOB_TITLE VARCHAR2(150);
        V_SCORE NUMBER;
        V_REQUIRED NUMBER;
        V_EDUCATION NUMBER;
        V_EXPERIENCE NUMBER;
        V_PREFERRED NUMBER;

        V_LINE VARCHAR2(4000);
        V_FOUND BOOLEAN := FALSE;

    BEGIN
        V_QUESTION := LOWER(TRIM(P_QUESTION));

        IF V_QUESTION IS NULL THEN
            P_ANSWER := 'Please enter a question.';
            RETURN;
        END IF;

        P_ANSWER := EMPTY_CLOB();

        -- 1. GENERAL SKILLMATCH QUESTIONS
        IF INSTR(V_QUESTION, 'what can skillmatch') > 0
           OR INSTR(V_QUESTION, 'what is skillmatch') > 0
           OR INSTR(V_QUESTION, 'about skillmatch') > 0
           OR INSTR(V_QUESTION, 'what does skillmatch') > 0
           OR INSTR(V_QUESTION, 'features of skillmatch') > 0
           OR INSTR(V_QUESTION, 'how does skillmatch') > 0
           OR INSTR(V_QUESTION, 'how can skillmatch') > 0
           OR INSTR(V_QUESTION, 'tell me about skillmatch') > 0
        THEN
            P_ANSWER :=
                'SkillMatch Rwanda is a job matching and skills gap analysis platform.' ||
                CHR(10) || CHR(10) ||
                'The platform helps jobseekers and employers through:' ||
                CHR(10) ||
                '- Skills-based job matching' || CHR(10) ||
                '- Job application management' || CHR(10) ||
                '- Skills gap identification' || CHR(10) ||
                '- Training recommendations' || CHR(10) ||
                '- Rwanda labour market analysis' || CHR(10) ||
                '- Employment forecasting' || CHR(10) || CHR(10) ||
                'Its goal is to connect people''s skills with suitable employment opportunities.';

        -- 2. SKILLS GAP AND TRAINING QUESTIONS
        ELSIF REGEXP_LIKE(V_QUESTION, '(^|[^a-z])skills?([^a-z]|$)')
           OR REGEXP_LIKE(V_QUESTION, '(^|[^a-z])training([^a-z]|$)')
           OR REGEXP_LIKE(V_QUESTION, '(^|[^a-z])gaps?([^a-z]|$)')
        THEN
            P_ANSWER :=
                'Identified skills gaps and available training:' || CHR(10);

            FOR R IN (
    SELECT DISTINCT
        SKILL_NAME,
        GAP_DESCRIPTION,
        GAP_STATUS,
        TRAINING_TITLE,
        PROVIDER
    FROM VW_SM_SKILLS_TRAINING
    ORDER BY SKILL_NAME
)
            LOOP
                V_FOUND := TRUE;

                V_LINE :=
                    'Skill: ' || R.SKILL_NAME || CHR(10) ||
                    'Gap: ' || R.GAP_DESCRIPTION || CHR(10) ||
                    'Status: ' || R.GAP_STATUS || CHR(10) ||
                    'Training: ' ||
                    NVL(R.TRAINING_TITLE, 'No training listed') || CHR(10) ||
                    'Provider: ' ||
                    NVL(R.PROVIDER, 'Not specified') || CHR(10) ||
                    '------------------------' || CHR(10);

                P_ANSWER := P_ANSWER || V_LINE;
            END LOOP;

            IF NOT V_FOUND THEN
                P_ANSWER := 'No skills gaps or training records were found.';
            END IF;

        -- 3. JOB MATCHING QUESTIONS
        ELSIF REGEXP_LIKE(V_QUESTION, '(^|[^a-z])match([^a-z]|$)')
           OR REGEXP_LIKE(V_QUESTION, '(^|[^a-z])score([^a-z]|$)')
           OR INSTR(V_QUESTION, 'recommend') > 0
        THEN
            BEGIN
                SELECT
                    JOB_TITLE,
                    TOTAL_MATCH_SCORE,
                    REQUIRED_SKILL_SCORE,
                    EDUCATION_SCORE,
                    EXPERIENCE_SCORE,
                    PREFERRED_SKILL_SCORE
                INTO
                    V_JOB_TITLE,
                    V_SCORE,
                    V_REQUIRED,
                    V_EDUCATION,
                    V_EXPERIENCE,
                    V_PREFERRED
                FROM VW_SM_MATCH_OVERVIEW
                ORDER BY MATCH_DATE DESC
                FETCH FIRST 1 ROW ONLY;

                P_ANSWER :=
                    'Latest job matching result:' || CHR(10) ||
                    'Job: ' || V_JOB_TITLE || CHR(10) ||
                    'Total match score: ' || V_SCORE || '/100' || CHR(10) ||
                    'Required skills: ' || V_REQUIRED || '/50' || CHR(10) ||
                    'Education: ' || V_EDUCATION || '/20' || CHR(10) ||
                    'Experience: ' || V_EXPERIENCE || '/20' || CHR(10) ||
                    'Preferred skills: ' || V_PREFERRED || '/10' || CHR(10) ||
                    'The score indicates fit, not a guarantee of employment.';

            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    P_ANSWER := 'There are no job matching results yet.';
            END;

        -- 4. LABOUR-MARKET FORECAST QUESTIONS
        ELSIF INSTR(V_QUESTION, 'forecast') > 0
           OR INSTR(V_QUESTION, 'prediction') > 0
           OR INSTR(V_QUESTION, 'future') > 0
           OR INSTR(V_QUESTION, 'unemployment rate') > 0
        THEN
            P_ANSWER := 'Labour-market forecast results:' || CHR(10);

            FOR R IN (
                SELECT
                    FORECAST_YEAR,
                    METHOD_NAME,
                    FORECAST_RATE,
                    MAE
                FROM VW_SM_FORECAST
                WHERE FORECAST_YEAR = (
                    SELECT MAX(FORECAST_YEAR)
                    FROM VW_SM_FORECAST
                )
                ORDER BY MAE
            )
            LOOP
                V_FOUND := TRUE;

                V_LINE :=
                    'Year: ' || R.FORECAST_YEAR ||
                    ' | Method: ' || R.METHOD_NAME ||
                    ' | Forecast: ' || R.FORECAST_RATE || '%' ||
                    ' | MAE: ' || R.MAE || CHR(10);

                P_ANSWER := P_ANSWER || V_LINE;
            END LOOP;

            IF NOT V_FOUND THEN
                P_ANSWER := 'No forecast results are available.';
            ELSE
                P_ANSWER := P_ANSWER ||
                    'The method with the lowest MAE performed better ' ||
                    'in the historical back-test. Forecasts are not guarantees.';
            END IF;

        -- 5. EMPLOYMENT QUESTIONS
        ELSIF REGEXP_LIKE(V_QUESTION, '(^|[^a-z])employment([^a-z]|$)')
           OR REGEXP_LIKE(V_QUESTION, '(^|[^a-z])employed([^a-z]|$)')
           OR REGEXP_LIKE(V_QUESTION, '(^|[^a-z])unemployed([^a-z]|$)')
           OR REGEXP_LIKE(V_QUESTION, '(^|[^a-z])labour([^a-z]|$)')
           OR REGEXP_LIKE(V_QUESTION, '(^|[^a-z])labor([^a-z]|$)')
        THEN
            P_ANSWER :=
                'Employment analysis from NISR survey records:' || CHR(10);

            FOR R IN (
                SELECT
                    EMPLOYMENT_STATUS,
                    RECORD_COUNT,
                    PERCENTAGE
                FROM VW_SM_EMPLOYMENT_ANALYSIS
                ORDER BY EMPLOYMENT_STATUS
            )
            LOOP
                V_FOUND := TRUE;

                V_LINE :=
                    'Status code: ' || R.EMPLOYMENT_STATUS ||
                    ' | Records: ' || R.RECORD_COUNT ||
                    ' | Percentage: ' || R.PERCENTAGE || '%' ||
                    CHR(10);

                P_ANSWER := P_ANSWER || V_LINE;
            END LOOP;

            IF NOT V_FOUND THEN
                P_ANSWER := 'No employment analysis records were found.';
            ELSE
                P_ANSWER := P_ANSWER ||
                    'These are unweighted sample-record percentages.';
            END IF;

        -- 6. EDUCATION QUESTIONS
        ELSIF INSTR(V_QUESTION, 'education') > 0
           OR INSTR(V_QUESTION, 'qualification') > 0
        THEN
            P_ANSWER :=
                'Education analysis from NISR survey records:' || CHR(10);

            FOR R IN (
                SELECT
                    EDUCATION_LEVEL,
                    RECORD_COUNT,
                    PERCENTAGE
                FROM VW_SM_EDUCATION_ANALYSIS
                ORDER BY EDUCATION_LEVEL
            )
            LOOP
                V_FOUND := TRUE;

                V_LINE :=
                    'Education code: ' || R.EDUCATION_LEVEL ||
                    ' | Records: ' || R.RECORD_COUNT ||
                    ' | Percentage: ' || R.PERCENTAGE || '%' ||
                    CHR(10);

                P_ANSWER := P_ANSWER || V_LINE;
            END LOOP;

            IF NOT V_FOUND THEN
                P_ANSWER := 'No education analysis records were found.';
            ELSE
                P_ANSWER := P_ANSWER ||
                    'These are unweighted sample-record percentages.';
            END IF;

        -- 7. GENERAL FALLBACK
        ELSE
            P_ANSWER :=
                'I could not identify that question. Try asking about:' ||
                CHR(10) ||
                '- Job matching scores' || CHR(10) ||
                '- Missing skills and training' || CHR(10) ||
                '- Employment analysis' || CHR(10) ||
                '- Education analysis' || CHR(10) ||
                '- Labour-market forecasts';
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            P_ANSWER := 'Unable to answer this question: ' || SQLERRM;

    END ASK;

END SM_ASK_PKG;
/


SET SERVEROUTPUT ON;

DECLARE
    V_ANSWER CLOB;
BEGIN
    SM_ASK_PKG.ASK('What can SkillMatch do?', V_ANSWER);
    DBMS_OUTPUT.PUT_LINE(DBMS_LOB.SUBSTR(V_ANSWER, 4000, 1));

    SM_ASK_PKG.ASK('What training is available?', V_ANSWER);
    DBMS_OUTPUT.PUT_LINE(DBMS_LOB.SUBSTR(V_ANSWER, 4000, 1));

    SM_ASK_PKG.ASK('What is the unemployment rate forecast?', V_ANSWER);
    DBMS_OUTPUT.PUT_LINE(DBMS_LOB.SUBSTR(V_ANSWER, 4000, 1));
END;
/

-- Testing

SET SERVEROUTPUT ON;

DECLARE
    V_ANSWER CLOB;
BEGIN
    SM_ASK_PKG.ASK('What is my latest matching score?', V_ANSWER);
    DBMS_OUTPUT.PUT_LINE('MATCHING:');
    DBMS_OUTPUT.PUT_LINE(DBMS_LOB.SUBSTR(V_ANSWER, 4000, 1));

    SM_ASK_PKG.ASK('Show employment analysis', V_ANSWER);
    DBMS_OUTPUT.PUT_LINE('EMPLOYMENT:');
    DBMS_OUTPUT.PUT_LINE(DBMS_LOB.SUBSTR(V_ANSWER, 4000, 1));
END;
/


SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'SM_ASK_PKG'
ORDER BY OBJECT_TYPE;


ALTER PACKAGE SM_ASK_PKG COMPILE BODY;


SELECT LINE, POSITION, TEXT
FROM USER_ERRORS
WHERE NAME = 'SM_ASK_PKG'
AND TYPE = 'PACKAGE BODY';
