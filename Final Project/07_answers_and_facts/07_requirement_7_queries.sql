
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 7: ANSWERS TO PROPOSAL QUESTIONS
-- QUESTIONS 9 TO 16
-- ============================================================

SET PAGESIZE 100
SET LINESIZE 180
SET FEEDBACK ON
SET VERIFY OFF

-- ============================================================
-- QUESTION 9
-- How many nannies are registered in the system?
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 9
PROMPT TOTAL REGISTERED NANNIES
PROMPT ==========================================

SELECT
    COUNT(*) AS TOTAL_REGISTERED_NANNIES
FROM NANNIES;


-- ============================================================
-- QUESTION 10
-- How many nannies are currently available?
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 10
PROMPT CURRENTLY AVAILABLE NANNIES
PROMPT ==========================================

SELECT
    COUNT(*) AS AVAILABLE_NANNIES
FROM NANNIES
WHERE UPPER(TRIM(AVAILABILITY_STATUS)) = 'AVAILABLE';

PROMPT
PROMPT AVAILABILITY INFORMATION STATUS

SELECT
    COUNT(*) AS TOTAL_NANNIES,
    COUNT(AVAILABILITY_STATUS) AS RECORDED_AVAILABILITY,
    COUNT(*) - COUNT(AVAILABILITY_STATUS) AS MISSING_AVAILABILITY
FROM NANNIES;


-- ============================================================
-- QUESTION 11
-- Which districts have the highest number of available nannies?
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 11
PROMPT AVAILABLE NANNIES BY DISTRICT
PROMPT ==========================================

SELECT
    DISTRICT,
    COUNT(*) AS AVAILABLE_NANNIES
FROM NANNIES
WHERE UPPER(TRIM(AVAILABILITY_STATUS)) = 'AVAILABLE'
GROUP BY DISTRICT
ORDER BY AVAILABLE_NANNIES DESC, DISTRICT;


-- ============================================================
-- QUESTION 12
-- Which nanny skills are most requested by parents?
-- Available data: job-posting categories.
-- These categories do not directly measure requested skills.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 12
PROMPT JOB POSTINGS BY CATEGORY
PROMPT ==========================================

SELECT
    JOB_TITLE,
    COUNT(*) AS TOTAL_POSTINGS
FROM JOB_POSTINGS
GROUP BY JOB_TITLE
ORDER BY TOTAL_POSTINGS DESC, JOB_TITLE;


-- ============================================================
-- QUESTION 13
-- How many job vacancies are open, closed or filled?
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 13
PROMPT JOB VACANCIES BY STATUS
PROMPT ==========================================

SELECT
    JOB_STATUS,
    COUNT(*) AS TOTAL_VACANCIES
FROM JOB_POSTINGS
GROUP BY JOB_STATUS
ORDER BY JOB_STATUS;


-- ============================================================
-- QUESTION 14
-- How many applications have been received, accepted or rejected?
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 14
PROMPT APPLICATIONS BY STATUS
PROMPT ==========================================

SELECT
    APPLICATION_STATUS,
    COUNT(*) AS TOTAL_APPLICATIONS
FROM APPLICATIONS
GROUP BY APPLICATION_STATUS
ORDER BY APPLICATION_STATUS;


-- ============================================================
-- QUESTION 15
-- What percentage of completed recruitment vacancies
-- have been successfully filled?
--
-- Completed vacancies = FILLED + CLOSED.
-- Successfully filled vacancies = FILLED.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 15
PROMPT SUCCESSFUL RECRUITMENT PERCENTAGE
PROMPT ==========================================

SELECT
    COUNT(
        CASE
            WHEN JOB_STATUS IN ('FILLED', 'CLOSED')
            THEN 1
        END
    ) AS COMPLETED_VACANCIES,

    COUNT(
        CASE
            WHEN JOB_STATUS = 'FILLED'
            THEN 1
        END
    ) AS SUCCESSFULLY_FILLED,

    ROUND(
        COUNT(
            CASE
                WHEN JOB_STATUS = 'FILLED'
                THEN 1
            END
        ) * 100.0 /
        NULLIF(
            COUNT(
                CASE
                    WHEN JOB_STATUS IN ('FILLED', 'CLOSED')
                    THEN 1
                END
            ),
            0
        ),
        2
    ) AS SUCCESSFUL_FILL_PERCENTAGE

FROM JOB_POSTINGS;


-- ============================================================
-- QUESTION 16
-- How many successful recruitments take place each month?
--
-- Employment contract start dates are used to identify
-- recruitments that resulted in employment contracts.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 7 - QUESTION 16
PROMPT SUCCESSFUL RECRUITMENTS PER MONTH
PROMPT ==========================================

SELECT
    TO_CHAR(START_DATE, 'YYYY-MM') AS RECRUITMENT_MONTH,
    COUNT(*) AS SUCCESSFUL_RECRUITMENTS
FROM EMPLOYMENT_CONTRACTS
WHERE START_DATE IS NOT NULL
GROUP BY TO_CHAR(START_DATE, 'YYYY-MM')
ORDER BY RECRUITMENT_MONTH;


PROMPT
PROMPT ==========================================
PROMPT END OF REQUIREMENT 7 QUERIES
PROMPT ==========================================
