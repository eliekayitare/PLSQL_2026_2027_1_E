-- ===========================================
-- SCRIPT  : 07_package_management.sql
-- Phase   : 5 - Package management (for the DBA)
-- Purpose : status, size and dependencies of the four packages,
--           recompile registrar_pkg, retire the old standalone objects
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name FORMAT A22
COLUMN name        FORMAT A22
COLUMN referenced_name FORMAT A22

-- 1. The four packages: specification and body, status, source lines
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY o.object_name, o.object_type;

-- 2. Packages that depend on reg_constants_pkg and reg_util_pkg
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    type IN ('PACKAGE', 'PACKAGE BODY')
ORDER  BY referenced_name, name, type;

-- 3. Recompile the body of registrar_pkg and show it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- 4a. Does any package still use a standalone function or procedure?
--     (0 rows means no package depends on them)
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE')
AND    referenced_owner = USER;

-- 4b. Drop the old standalone Assignment 4 functions and procedures
BEGIN
  FOR r IN (SELECT object_name, object_type
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            ORDER  BY object_type, object_name) LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
  END LOOP;
END;
/

-- 4c. List USER_OBJECTS again
SELECT object_name, object_type, status
FROM   user_objects
ORDER  BY object_type, object_name;
