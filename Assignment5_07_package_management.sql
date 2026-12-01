-- ============================================================================
-- Script  : 07_package_management.sql
-- Phase   : Phase 5.2 - Package Inspection, Dependencies, Recompilation &
--           Retiring Legacy Assignment 4 Standalone Routines
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 1. List the four packages (SPEC & BODY) with status and line count
-- ----------------------------------------------------------------------------
PROMPT === 1. PACKAGE STATUS AND SOURCE LINE COUNTS ===

SELECT o.object_name,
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
 GROUP BY o.object_name, o.object_type, o.status
 ORDER BY o.object_name, o.object_type;

-- ----------------------------------------------------------------------------
-- 2. Show packages depending on REG_CONSTANTS_PKG and REG_UTIL_PKG
-- ----------------------------------------------------------------------------
PROMPT === 2. DEPENDENCIES ON REG_CONSTANTS_PKG AND REG_UTIL_PKG ===

SELECT name            AS dependent_object,
       type            AS dependent_type,
       referenced_name AS referenced_package,
       referenced_type
  FROM user_dependencies
 WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
   AND referenced_type = 'PACKAGE'
 ORDER BY referenced_name, name, type;

-- ----------------------------------------------------------------------------
-- 3. Recompile REGISTRAR_PKG body and verify VALID status
-- ----------------------------------------------------------------------------
PROMPT === 3. RECOMPILE REGISTRAR_PKG BODY ===

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;

-- ----------------------------------------------------------------------------
-- 4. Retire old Assignment 4 standalone functions and procedures
-- ----------------------------------------------------------------------------
PROMPT === 4A. VERIFY NO PACKAGE DEPENDS ON STANDALONE ROUTINES ===

SELECT d.name            AS package_name,
       d.type            AS package_type,
       d.referenced_name AS standalone_routine,
       d.referenced_type
  FROM user_dependencies d
 WHERE d.name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
   AND d.referenced_type IN ('FUNCTION', 'PROCEDURE');

PROMPT === 4B. DROP LEGACY STANDALONE FUNCTIONS AND PROCEDURES ===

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

PROMPT === 4C. FINAL INVENTORY OF USER_OBJECTS ===

SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;
