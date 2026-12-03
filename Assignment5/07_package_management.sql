-- ============================================================================
-- SCRIPT  : 07_package_management.sql
-- PURPOSE : Package status, source line counts, dependency checks, body recompile,
--           and retirement of legacy Assignment 4 standalone routines
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 1. List all four packages (SPEC & BODY) with status and source line count
-- ----------------------------------------------------------------------------
SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
       ON o.object_name = s.name
      AND o.object_type = s.type
WHERE o.object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
  AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- ----------------------------------------------------------------------------
-- 2. Show dependencies on REG_CONSTANTS_PKG and REG_UTIL_PKG
-- ----------------------------------------------------------------------------
SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name, type;

-- ----------------------------------------------------------------------------
-- 3. Recompile REGISTRAR_PKG body and verify VALID status
-- ----------------------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- ----------------------------------------------------------------------------
-- 4. Verify no package depends on old standalone Assignment 4 objects,
--    then drop all standalone FUNCTION and PROCEDURE objects
-- ----------------------------------------------------------------------------
SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION', 'PROCEDURE')
  AND referenced_owner = USER
ORDER BY name, referenced_name;

BEGIN
    FOR obj IN (
        SELECT object_name, object_type
          FROM user_objects
         WHERE object_type IN ('FUNCTION', 'PROCEDURE')
         ORDER BY object_type, object_name
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || obj.object_type || ' ' || obj.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || obj.object_type || ': ' || obj.object_name);
    END LOOP;
END;
/

-- ----------------------------------------------------------------------------
-- 5. Final check of USER_OBJECTS after retiring standalone routines
-- ----------------------------------------------------------------------------
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE', 'TABLE', 'SEQUENCE')
ORDER BY object_type, object_name;