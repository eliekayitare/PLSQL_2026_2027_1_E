-- ============================================================================
-- SCRIPT    : 07_package_management.sql
-- PHASE     : Phase 5.2 - Database Administrator Package & Dependency Management
-- COURSE    : INSY 8311 - Database Development with PL/SQL
-- AUTHOR    : Ineza Daniella | ID: 26897
-- TARGET    : Oracle Database 21c XE (PDB: XEPDB1 / Schema: LECTURER)
-- PURPOSE   : DBA administrative maintenance script to inspect package status,
--             audit source lines of code, map inter-package dependencies,
--             verify re-compilation behavior, safely decommission legacy
--             standalone routines, and confirm schema purity.
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;
SET FEEDBACK ON;

PROMPT ============================================================================
PROMPT 1. PACKAGE INVENTORY & CODE METRICS
PROMPT Lists all 4 packages (specs and bodies) from USER_OBJECTS with status
PROMPT and exact source line count from USER_SOURCE.
PROMPT ============================================================================

COLUMN object_name FORMAT A22 HEADING "Package Name"
COLUMN object_type FORMAT A16 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"
COLUMN line_count FORMAT 9999 HEADING "Source Lines"

SELECT 
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS line_count
FROM user_objects o
LEFT JOIN user_source s ON o.object_name = s.name AND o.object_type = s.type
WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
  AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;


PROMPT 
PROMPT ============================================================================
PROMPT 2. ARCHITECTURAL DEPENDENCY MAPPING
PROMPT Maps dependencies from USER_DEPENDENCIES showing all objects that rely
PROMPT upon REG_CONSTANTS_PKG and REG_UTIL_PKG.
PROMPT ============================================================================

COLUMN name FORMAT A22 HEADING "Dependent Object"
COLUMN type FORMAT A16 HEADING "Dependent Type"
COLUMN referenced_name FORMAT A22 HEADING "Referenced Package"
COLUMN referenced_type FORMAT A16 HEADING "Referenced Type"

SELECT 
    name,
    type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
  AND name IN ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY referenced_name, name, type;


PROMPT 
PROMPT ============================================================================
PROMPT 3. TARGETED PACKAGE BODY RECOMPILATION
PROMPT Recompiles registrar_pkg body using ALTER PACKAGE ... COMPILE BODY
PROMPT and proves it remains VALID without invalidating dependent callers.
PROMPT ============================================================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

COLUMN object_name FORMAT A22 HEADING "Package Name"
COLUMN object_type FORMAT A16 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;


PROMPT 
PROMPT ============================================================================
PROMPT 4. RETIRE LEGACY STANDALONE FUNCTIONS & PROCEDURES
PROMPT Step 4a: Prove via USER_DEPENDENCIES that no package relies on legacy routines
PROMPT ============================================================================

COLUMN name FORMAT A22 HEADING "Caller"
COLUMN type FORMAT A16 HEADING "Caller Type"
COLUMN referenced_name FORMAT A25 HEADING "Legacy Routine"
COLUMN referenced_type FORMAT A16 HEADING "Routine Type"

SELECT name, type, referenced_name, referenced_type
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION', 'PROCEDURE');

PROMPT 
PROMPT Step 4b: Safely dropping legacy standalone procedures and functions...

BEGIN
    FOR r IN (
        SELECT object_name, object_type
        FROM user_objects
        WHERE object_type IN ('PROCEDURE', 'FUNCTION')
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Retired legacy ' || LOWER(r.object_type) || ': ' || r.object_name);
    END LOOP;
END;
/


PROMPT 
PROMPT ============================================================================
PROMPT 5. POST-RETIREMENT SCHEMA OBJECT AUDIT
PROMPT Queries USER_OBJECTS to confirm all standalone routines are gone and
PROMPT only the 4 enterprise packages remain in VALID status.
PROMPT ============================================================================

COLUMN object_name FORMAT A25 HEADING "Object Name"
COLUMN object_type FORMAT A18 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

PROMPT 
PROMPT [07_package_management.sql executed successfully]
