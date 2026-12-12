
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 8: RECRUITMENT PREDICTION
-- ============================================================
-- Prediction target:
-- Number of successful nanny recruitments.
--
-- Historical data:
-- Employment contract start dates.
--
-- Prediction methods compared in the notebook:
-- 1. Three-Month Moving Average
-- 2. Linear Regression
--
-- Selected method:
-- Three-Month Moving Average
--
-- The forecast is implemented in:
-- NANNY_BUSINESS_RULES.ADMIN_RECRUITMENT_FORECAST
-- ============================================================


SET SERVEROUTPUT ON SIZE UNLIMITED;


-- ============================================================
-- 1. DISPLAY HISTORICAL RECRUITMENT DATA
-- Last 12 completed months.
-- The current incomplete month is excluded.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 8 - HISTORICAL RECRUITMENT DATA
PROMPT ==========================================

SELECT
    TO_CHAR(TRUNC(START_DATE, 'MM'), 'YYYY-MM')
        AS RECRUITMENT_MONTH,
    COUNT(*) AS SUCCESSFUL_RECRUITMENTS
FROM EMPLOYMENT_CONTRACTS
WHERE START_DATE >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -12)
  AND START_DATE < TRUNC(SYSDATE, 'MM')
GROUP BY TRUNC(START_DATE, 'MM')
ORDER BY TRUNC(START_DATE, 'MM');


-- ============================================================
-- 2. DISPLAY TOTAL SUCCESSFUL RECRUITMENTS
-- For the same 12 completed months.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT TOTAL HISTORICAL SUCCESSFUL RECRUITMENTS
PROMPT ==========================================

SELECT
    COUNT(*) AS TOTAL_SUCCESSFUL_RECRUITMENTS
FROM EMPLOYMENT_CONTRACTS
WHERE START_DATE >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -12)
  AND START_DATE < TRUNC(SYSDATE, 'MM');


-- ============================================================
-- 3. RUN THE RECRUITMENT FORECAST
-- The procedure checks administrator access.
-- Administrator ID 1901 was used in the project test.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 8 - RECRUITMENT FORECAST
PROMPT ==========================================

BEGIN
    NANNY_BUSINESS_RULES.ADMIN_RECRUITMENT_FORECAST(1901);
END;
/


-- ============================================================
-- 4. VERIFY PACKAGE AND PACKAGE BODY
-- Both objects should be VALID.
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT REQUIREMENT 8 - PACKAGE VERIFICATION
PROMPT ==========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'NANNY_BUSINESS_RULES'
  AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_TYPE;


-- ============================================================
-- END OF REQUIREMENT 8
-- ============================================================
