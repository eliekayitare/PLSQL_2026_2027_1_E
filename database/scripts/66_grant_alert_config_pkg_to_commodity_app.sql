-- ============================================================
-- CommodityIQ - Grant application access to alert configuration
-- File: 66_grant_alert_config_pkg_to_commodity_app.sql
-- Author: MANZI KEVIN
-- Purpose:
--   Allow the least-privilege COMMODITY_APP account to execute
--   PRICE_ALERT_CONFIG_PKG from the authenticated Flask endpoint.
--
-- Run as: COMMODITY_PROJECT (package owner)
-- This grants EXECUTE only; it does not grant table access.
-- ============================================================

SET DEFINE OFF;

PROMPT ============================================================
PROMPT Verify current schema owner
PROMPT ============================================================

SELECT USER AS CURRENT_SCHEMA FROM DUAL;

PROMPT ============================================================
PROMPT Grant EXECUTE on PRICE_ALERT_CONFIG_PKG to COMMODITY_APP
PROMPT ============================================================

GRANT EXECUTE ON PRICE_ALERT_CONFIG_PKG TO COMMODITY_APP;

PROMPT ============================================================
PROMPT Verify the grant
PROMPT ============================================================

SELECT
    TABLE_NAME,
    GRANTEE,
    PRIVILEGE,
    GRANTOR
FROM USER_TAB_PRIVS_MADE
WHERE TABLE_NAME = 'PRICE_ALERT_CONFIG_PKG'
  AND GRANTEE = 'COMMODITY_APP'
  AND PRIVILEGE = 'EXECUTE';

PROMPT ============================================================
PROMPT Script 66 completed.
PROMPT ============================================================
