-- ===========================================
-- SCRIPT : 07_package_management.sql (Phase 5.2)
-- Purpose: DBA script - status, dependencies, recompile, retire old objects
-- Author : Marwan Essameldin | ID: 28860
-- ===========================================
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name FORMAT A25
COLUMN name FORMAT A25
COLUMN referenced_name FORMAT A25

-- 1. Packages: status + number of source lines
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE','PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER BY o.object_name, o.object_type;

-- 2. Who depends on reg_constants_pkg and reg_util_pkg
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
AND    name IN ('REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER BY referenced_name, name, type;

-- 3. Recompile the body and show it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'REGISTRAR_PKG';

-- 4a. Does any package still use a standalone function/procedure?
SELECT d.name, d.type, d.referenced_name, d.referenced_type
FROM   user_dependencies d
WHERE  d.type IN ('PACKAGE','PACKAGE BODY')
AND    d.name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
AND    d.referenced_type IN ('FUNCTION','PROCEDURE');
-- Expected: no rows selected

-- 4b. Drop the old standalone objects
BEGIN
  FOR o IN (SELECT object_name, object_type FROM user_objects
            WHERE  object_type IN ('FUNCTION','PROCEDURE')) LOOP
    EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || o.object_type || ' ' || o.object_name);
  END LOOP;
END;
/

-- 4c. List objects again
SELECT object_name, object_type, status FROM user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
ORDER BY object_type, object_name;
