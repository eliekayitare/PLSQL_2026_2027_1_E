-- ============================================================
-- FILE: 07_package_management.sql
-- PROJECT: Registrar Module 2.0
-- PURPOSE: Registrar Module 2.0 package management.
-- RULES: R1-R10
-- IMPORTANT: Review object status and commit only intended changes.
-- Author  : [SHEMA CEDRIC] ID  : [29545]
-- ===========================================================

SET SERVEROUTPUT ON;

-- ------------------------------------------------------------
-- 1. PACKAGE OBJECTS AND STATUS
-- ------------------------------------------------------------

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_NAME, OBJECT_TYPE;


-- ------------------------------------------------------------
-- 2. SOURCE LINE COUNT FOR EACH PACKAGE
-- ------------------------------------------------------------

SELECT
    NAME AS PACKAGE_NAME,
    TYPE AS SOURCE_TYPE,
    COUNT(*) AS SOURCE_LINES
FROM USER_SOURCE
WHERE NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
GROUP BY NAME, TYPE
ORDER BY NAME, TYPE;


-- ------------------------------------------------------------
-- 3. PACKAGE DEPENDENCIES
-- ------------------------------------------------------------

SELECT
    NAME AS DEPENDENT_OBJECT,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY REFERENCED_NAME, NAME;


-- ------------------------------------------------------------
-- 4. RECOMPILE REGISTRAR PACKAGE BODY
-- ------------------------------------------------------------

ALTER PACKAGE registrar_pkg COMPILE BODY;


-- Verify compilation.
SHOW ERRORS PACKAGE BODY registrar_pkg;


SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
ORDER BY OBJECT_TYPE;


-- ------------------------------------------------------------
-- 5. IDENTIFY OLD STANDALONE FUNCTIONS AND PROCEDURES
-- ------------------------------------------------------------

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;


-- ------------------------------------------------------------
-- 6. CHECK DEPENDENCIES OF OLD STANDALONE OBJECTS
-- ------------------------------------------------------------

SELECT
    NAME AS DEPENDENT_OBJECT,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME AS OLD_OBJECT,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY REFERENCED_NAME, NAME;
-- ============================================================
-- END OF PHASE 6
-- ============================================================