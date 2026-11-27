-- ===========================================
-- SCRIPT  : 07_package_management.sql  (Phase 5, part 2)
-- Purpose : DBA script - inspect, recompile and retire old objects
-- Author  : Keza Edwina | ID: 28073
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name FORMAT A25
COLUMN name        FORMAT A25
COLUMN referenced_name FORMAT A25

PROMPT === 1. The four packages: status and source lines ===
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE  s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY o.object_name, o.object_type;

PROMPT === 2. Who depends on reg_constants_pkg and reg_util_pkg ===
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY referenced_name, name, type;

PROMPT === 3. Recompile the body of registrar_pkg ===
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

PROMPT === 4a. Do any packages still use standalone functions/procedures? (expect no rows) ===
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE');

PROMPT === 4b. Standalone objects BEFORE the drop ===
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

PROMPT === 4c. Drop the old standalone Assignment 4 objects ===
-- Safety: an object is dropped only if no package depends on it.
-- If your schema holds standalone objects from OTHER assignments, add their
-- names to the exclusion list below before running this block.
DECLARE
  v_used NUMBER;
BEGIN
  FOR o IN (SELECT object_name, object_type
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            -- AND object_name NOT IN ('KEEP_ME_1', 'KEEP_ME_2')
            ORDER  BY object_type, object_name) LOOP
    SELECT COUNT(*) INTO v_used
    FROM   user_dependencies
    WHERE  referenced_name = o.object_name
    AND    name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG');

    IF v_used = 0 THEN
      EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
      DBMS_OUTPUT.PUT_LINE('Dropped ' || o.object_type || ' ' || o.object_name);
    ELSE
      DBMS_OUTPUT.PUT_LINE('SKIPPED (still used by a package): ' || o.object_name);
    END IF;
  END LOOP;
END;
/

PROMPT === 4d. USER_OBJECTS after the clean-up ===
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;
