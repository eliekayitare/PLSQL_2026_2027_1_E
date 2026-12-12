-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 62_create_commodity_app_login_view.sql
-- Author: Manzi Kevin
-- Purpose: Create a restricted view over APP_USERS that exposes
--          only the five columns required for login authentication.
--          Grant SELECT on the view to COMMODITY_APP.
--
-- Connection: Run as COMMODITY_PROJECT schema owner.
-- Prerequisite: Script 61 must have been run first so that
--               COMMODITY_APP already exists.
-- ============================================================

-- 1. Create (or replace) the restricted login view.
--    Exposes exactly the five columns needed by auth_service.py.
--    EMAIL, CREATED_AT, LAST_LOGIN_AT and all other columns
--    are intentionally excluded.

CREATE OR REPLACE VIEW vw_commodity_app_login AS
SELECT
    user_id,
    username,
    full_name,
    password_hash,
    is_active
FROM app_users;

-- 2. Grant SELECT on the view to COMMODITY_APP.
--    This replaces the failed column-level SELECT grant in script 61.

GRANT SELECT ON vw_commodity_app_login TO commodity_app;

-- 3. Verify: confirm the view exists and the grant is recorded.

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'VW_COMMODITY_APP_LOGIN'
  AND object_type = 'VIEW';

SELECT
    grantee,
    privilege,
    table_name
FROM user_tab_privs
WHERE table_name = 'VW_COMMODITY_APP_LOGIN'
  AND grantee    = 'COMMODITY_APP';
