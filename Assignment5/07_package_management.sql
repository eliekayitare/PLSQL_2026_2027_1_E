SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- SCRIPT : 07_package_management.sql
-- Phase  : 5.2 - Package Status, Dependencies, and Recompilation
-- Schema : lecturer (XEPDB1)
-- Author : [Your Name] | ID: [Your ID]
-- ============================================================================

SELECT
    object_name,
    object_type,
    status,
    last_ddl_time
FROM user_objects
WHERE object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG',
    'REGISTRAR_LOG',
    'REGISTRAR_LOG_SEQ'
)
ORDER BY object_name, object_type;

SELECT
    name,
    type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE name IN (
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY name, referenced_name;

ALTER PACKAGE reg_constants_pkg COMPILE SPECIFICATION;
ALTER PACKAGE reg_util_pkg      COMPILE SPECIFICATION;
ALTER PACKAGE reg_util_pkg      COMPILE BODY;
ALTER PACKAGE registrar_pkg     COMPILE SPECIFICATION;
ALTER PACKAGE registrar_pkg     COMPILE BODY;
ALTER PACKAGE report_pkg        COMPILE SPECIFICATION;
ALTER PACKAGE report_pkg        COMPILE BODY;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY object_name, object_type;