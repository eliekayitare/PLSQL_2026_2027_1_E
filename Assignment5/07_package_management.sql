-- ============================================================================
-- SCRIPT: 07_package_management.sql
-- Purpose: Inspect package compilation status, dependencies, and explicit
--          recompilation of specifications and bodies
-- Author : Izere Umwali Christa | ID: 28285
-- ============================================================================

-- ==================== 5.2. Package status, dependencies and compile ====================
SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- Check current compilation status of all assignment packages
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
    'REPORT_PKG'
)
ORDER BY object_name, object_type;

-- Inspect dependencies between the packages
SELECT
    name         AS object_name,
    type         AS object_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
  AND referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY name, referenced_name;

-- Explicitly compile package specifications and bodies in dependency order
ALTER PACKAGE reg_constants_pkg COMPILE SPECIFICATION;
ALTER PACKAGE reg_util_pkg COMPILE SPECIFICATION;
ALTER PACKAGE reg_util_pkg COMPILE BODY;
ALTER PACKAGE registrar_pkg COMPILE SPECIFICATION;
ALTER PACKAGE registrar_pkg COMPILE BODY;
ALTER PACKAGE report_pkg COMPILE SPECIFICATION;
ALTER PACKAGE report_pkg COMPILE BODY;

-- Verify all packages are VALID after compilation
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