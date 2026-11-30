-- Assignment 5 
--Phase 5.2: Package management (DBA script)
-- Author : [kayitesi costah] | ID: [20251SEN112]
SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;
-- 1. Four packages: specification and body, status, source lines
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE  s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
AND    o.object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER  BY o.object_name, o.object_type;

-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
AND    name IN ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY referenced_name, name, type;

-- 3. Recompile registrar_pkg body and show that it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG';

-- 4a. Old standalone routines still present
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

-- 4b. Packages that still use a standalone function or procedure (expected: no rows)
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE');

-- 4c. Drop the old standalone routines: only those with the same name as a routine now
--     public in a package, and only if no package uses them. Anything else listed in 4a
--     (an Assignment 4 routine with another name) is dropped by hand: DROP PROCEDURE name;
BEGIN
  FOR r IN (SELECT o.object_name, o.object_type
            FROM   user_objects o
            WHERE  o.object_type IN ('FUNCTION', 'PROCEDURE')
            AND    o.object_name IN (SELECT UPPER(p.procedure_name) FROM user_procedures p
                                     WHERE  p.object_type = 'PACKAGE'
                                     AND    p.procedure_name IS NOT NULL)
            AND    NOT EXISTS (SELECT 1 FROM user_dependencies d
                               WHERE  d.referenced_name = o.object_name
                               AND    d.referenced_type = o.object_type
                               AND    d.type IN ('PACKAGE', 'PACKAGE BODY')))
  LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
  END LOOP;
END;
/

-- 4d. List USER_OBJECTS again
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;
