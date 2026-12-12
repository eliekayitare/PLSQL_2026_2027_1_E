-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 61_create_commodity_app_db_user.sql
-- Author: Manzi Kevin
-- Purpose: Create the COMMODITY_APP least-privilege database
--          account used by the Flask authentication service.
-- Connection: Run as DBA (SYS or SYSTEM).
--
-- NOTE: Oracle does not support column-level SELECT grants.
--   Restricted read access to APP_USERS is provided instead
--   by the view VW_COMMODITY_APP_LOGIN, created in script 62.
--   Run script 62 as COMMODITY_PROJECT after this script.
-- ============================================================

-- 1. Create the application account.

CREATE USER commodity_app
    IDENTIFIED BY "AUCA2025"
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    ACCOUNT UNLOCK;

-- 2. Allow the account to connect.

GRANT CREATE SESSION TO commodity_app;

-- 3. SELECT on APP_USERS is NOT granted here.
--    Oracle does not support column-level SELECT grants.
--    Restricted SELECT access is provided via the view
--    VW_COMMODITY_APP_LOGIN — see script 62.

-- 4. Allow updating LAST_LOGIN_AT only.
--    Column-level UPDATE is supported by Oracle.

GRANT UPDATE (last_login_at)
    ON commodity_project.app_users TO commodity_app;

-- 5. Allow executing the security package.

GRANT EXECUTE ON commodity_project.security_pkg TO commodity_app;

-- 6. Verify grants applied by this script.

SELECT privilege, table_name, column_name, grantee
FROM dba_col_privs
WHERE grantee    = 'COMMODITY_APP'
  AND table_name = 'APP_USERS'
ORDER BY privilege, column_name;

SELECT privilege, table_name, grantee
FROM dba_tab_privs
WHERE grantee = 'COMMODITY_APP'
ORDER BY privilege;
