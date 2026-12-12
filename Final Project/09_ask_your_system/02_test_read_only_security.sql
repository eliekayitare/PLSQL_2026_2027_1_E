-- ============================================================
-- REQUIREMENT 9: READ-ONLY SECURITY TEST
-- Project: NannyConnect Rwanda
-- Account: NANNY_AI_READER
-- Purpose: Verify that the AI account can only read approved views.
-- ============================================================


-- 1. VERIFY CONNECTED ACCOUNT

SELECT USER AS CONNECTED_USER
FROM DUAL;


-- 2. CHECK SYSTEM PRIVILEGES

SELECT PRIVILEGE
FROM USER_SYS_PRIVS
ORDER BY PRIVILEGE;


-- 3. CHECK APPROVED VIEW ACCESS

SELECT OWNER, TABLE_NAME, PRIVILEGE
FROM USER_TAB_PRIVS
WHERE OWNER = 'NANNYCONNECT'
ORDER BY TABLE_NAME;


-- 4. VERIFY THAT ALL SEVEN APPROVED VIEWS ARE READABLE

SELECT * FROM NANNYCONNECT.AI_SYSTEM_OVERVIEW;

SELECT * FROM NANNYCONNECT.AI_NANNY_SUMMARY;

SELECT * FROM NANNYCONNECT.AI_JOB_SUMMARY;

SELECT * FROM NANNYCONNECT.AI_APPLICATION_SUMMARY;

SELECT * FROM NANNYCONNECT.AI_EMPLOYMENT_SUMMARY;

SELECT * FROM NANNYCONNECT.AI_MONTHLY_RECRUITMENTS;

SELECT * FROM NANNYCONNECT.AI_SERVICE_SUMMARY;


-- 5. MODIFICATION SECURITY TESTS
-- These statements were tested separately as NANNY_AI_READER.
-- Each attempt was rejected with ORA-01031:
-- INSUFFICIENT PRIVILEGES.
--
-- Do not uncomment and execute them as part of this script.

-- UPDATE NANNYCONNECT.AI_SYSTEM_OVERVIEW
-- SET TOTAL_USERS = 0;

-- INSERT INTO NANNYCONNECT.AI_SYSTEM_OVERVIEW (TOTAL_USERS)
-- VALUES (0);

-- DELETE FROM NANNYCONNECT.AI_SYSTEM_OVERVIEW;


-- ============================================================
-- EXPECTED RESULTS:
-- 1. Connected user: NANNY_AI_READER.
-- 2. System privilege: CREATE SESSION only.
-- 3. SELECT access to seven approved AI views.
-- 4. All seven views can be queried.
-- 5. UPDATE, INSERT and DELETE attempts are rejected.
-- ============================================================