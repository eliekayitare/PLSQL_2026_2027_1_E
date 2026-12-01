-- ===========================================
-- SCRIPT  : 07_package_management.sql
-- Phase   : 5.2 - Package management (for the DBA)
-- Purpose : list the 4 packages, show dependencies, recompile
--           registrar_pkg, retire the old Assignment 4 routines
--           (FN_ functions and PR_ procedures)
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name      FORMAT A30
COLUMN object_type      FORMAT A14
COLUMN status           FORMAT A8
COLUMN name             FORMAT A20
COLUMN type             FORMAT A14
COLUMN used_package     FORMAT A20
COLUMN used_by          FORMAT A20
COLUMN used_by_type     FORMAT A14
COLUMN package_name     FORMAT A20
COLUMN package_part     FORMAT A14
COLUMN old_object       FORMAT A30
COLUMN old_type         FORMAT A10

PROMPT ===== 1. The four packages (specification and body) and their status =====

SELECT object_name, object_type, status, last_ddl_time
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
AND    object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

PROMPT ===== 1b. Number of source lines of each part =====

SELECT name, type, COUNT(*) AS source_lines
FROM   user_source
WHERE  name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
GROUP BY name, type
ORDER BY name, type;

PROMPT ===== 2. Who depends on reg_constants_pkg and reg_util_pkg =====

SELECT referenced_name AS used_package,
       name            AS used_by,
       type            AS used_by_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
AND    name <> referenced_name
ORDER BY referenced_name, name, type;

PROMPT ===== 3. Recompile registrar_pkg body and check it is still VALID =====

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status, last_ddl_time
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

PROMPT ===== 4a. Old Assignment 4 standalone routines (FN_ and PR_) =====

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND   (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;

PROMPT ===== 4b. Does any package still use them? (expected: no rows selected) =====

SELECT d.name            AS package_name,
       d.type            AS package_part,
       d.referenced_name AS old_object,
       d.referenced_type AS old_type
FROM   user_dependencies d
WHERE  d.type IN ('PACKAGE', 'PACKAGE BODY')
AND    d.referenced_type IN ('FUNCTION', 'PROCEDURE')
AND    d.referenced_owner = USER
AND   (d.referenced_name LIKE 'FN\_%' ESCAPE '\' OR d.referenced_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY d.name;

PROMPT ===== 4c. Drop the old Assignment 4 routines =====

DECLARE
    v_dropped PLS_INTEGER := 0;
BEGIN
    FOR r IN (SELECT o.object_name, o.object_type
              FROM   user_objects o
              WHERE  o.object_type IN ('FUNCTION', 'PROCEDURE')
              AND   (o.object_name LIKE 'FN\_%' ESCAPE '\' OR o.object_name LIKE 'PR\_%' ESCAPE '\')
              AND    NOT EXISTS (SELECT 1
                                 FROM   user_dependencies d
                                 WHERE  d.referenced_name  = o.object_name
                                 AND    d.referenced_type  = o.object_type
                                 AND    d.referenced_owner = USER
                                 AND    d.type IN ('PACKAGE', 'PACKAGE BODY'))
              ORDER BY o.object_type, o.object_name)
    LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
        v_dropped := v_dropped + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(v_dropped || ' old object(s) dropped.');
END;
/

PROMPT ===== 4d. USER_OBJECTS after the clean-up =====

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;