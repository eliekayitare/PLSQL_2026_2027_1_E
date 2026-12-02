-- =====================================================================
-- FILE   : 07_package_management.sql
-- PHASE  : 5.2 - Package Management (7 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- DBA-style script : inventory of the four packages, dependencies,
-- recompile registrar_pkg, retire the old standalone objects.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET VERIFY OFF

PROMPT ==========================================================
PROMPT  1. Packages (spec + body) with status and source lines
PROMPT ==========================================================
COLUMN object_name FORMAT A22
COLUMN object_type FORMAT A14
COLUMN status      FORMAT A8
COLUMN loc         FORMAT 9999

WITH my_pkgs AS (
    SELECT 'REG_CONSTANTS_PKG' AS name FROM dual UNION ALL
    SELECT 'REG_UTIL_PKG'              FROM dual UNION ALL
    SELECT 'REGISTRAR_PKG'             FROM dual UNION ALL
    SELECT 'REPORT_PKG'                FROM dual
)
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type) AS loc
FROM   user_objects o
JOIN   my_pkgs      m ON m.name = o.object_name
WHERE  o.object_type IN ('PACKAGE','PACKAGE BODY')
ORDER  BY o.object_name, o.object_type;

PROMPT ==========================================================
PROMPT  2. Who depends on reg_constants_pkg and reg_util_pkg ?
PROMPT ==========================================================
COLUMN name              FORMAT A22
COLUMN type              FORMAT A14
COLUMN referenced_name   FORMAT A22

SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
AND    referenced_type IN ('PACKAGE')
ORDER  BY referenced_name, name;

PROMPT ==========================================================
PROMPT  3. Recompile registrar_pkg BODY and confirm it is VALID
PROMPT ==========================================================
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG';

PROMPT ==========================================================
PROMPT  4. Retire the old Assignment 4 standalone objects.
PROMPT  4a. Prove nothing else depends on them first:
PROMPT ==========================================================
WITH old_objs AS (
    -- Everything in the schema that is a FUNCTION or PROCEDURE
    SELECT object_name, object_type
    FROM   user_objects
    WHERE  object_type IN ('FUNCTION','PROCEDURE')
)
SELECT d.name AS dependent_object, d.type AS dependent_type,
       d.referenced_name AS old_standalone
FROM   user_dependencies d
JOIN   old_objs o ON o.object_name = d.referenced_name
                 AND o.object_type = d.referenced_type
WHERE  d.name NOT IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG',
                      'REGISTRAR_PKG','REPORT_PKG');

PROMPT ==========================================================
PROMPT  4b. Drop the standalone objects (safe anonymous block)
PROMPT ==========================================================
BEGIN
    FOR r IN (SELECT object_name, object_type
              FROM   user_objects
              WHERE  object_type IN ('FUNCTION','PROCEDURE')) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
            DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('Could not drop ' || r.object_name
                                     || ' : ' || SQLERRM);
        END;
    END LOOP;
END;
/

PROMPT ==========================================================
PROMPT  4c. USER_OBJECTS after retirement
PROMPT ==========================================================
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
ORDER  BY object_type, object_name;

PROMPT ==========================================================
PROMPT  Package management complete.
PROMPT  (README question 4: body recompile => dependents stay valid,
PROMPT   spec change => dependents go INVALID and recompile.)
PROMPT ==========================================================
