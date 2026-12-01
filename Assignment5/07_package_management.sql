-- ============================================================
-- Assignment 4 - Phase 5.2
-- File: 07_package_management.sql
-- Purpose: Inspect, recompile, and retire old standalone objects
-- ============================================================

SET SERVEROUTPUT ON;

-- ------------------------------------------------------------
-- 1. List the four packages: specification and body
--    Include status and source-line count
-- ------------------------------------------------------------

PROMPT
PROMPT === 1. PACKAGE STATUS AND SOURCE LINE COUNTS ===

SELECT o.object_name AS package_name,
       o.object_type,
       o.status,
       NVL(s.source_lines, 0) AS source_lines
FROM user_objects o
LEFT JOIN (
    SELECT name,
           type,
           COUNT(*) AS source_lines
    FROM user_source
    WHERE type IN ('PACKAGE', 'PACKAGE BODY')
    GROUP BY name, type
) s
    ON s.name = o.object_name
   AND s.type = o.object_type
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND o.object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REPORT_PKG',
      'REGISTRAR_PKG'
  )
ORDER BY o.object_name, o.object_type;


-- ------------------------------------------------------------
-- 2. Show packages that depend on REG_CONSTANTS_PKG
--    or REG_UTIL_PKG
-- ------------------------------------------------------------

PROMPT
PROMPT === 2. PACKAGE DEPENDENCIES ===

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_owner = USER
  AND referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name, type;


-- ------------------------------------------------------------
-- 3. Recompile REGISTRAR_PKG body and verify its status
-- ------------------------------------------------------------

PROMPT
PROMPT === 3. RECOMPILE REGISTRAR_PKG BODY ===

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

-- Display compilation errors if any exist
SHOW ERRORS PACKAGE BODY registrar_pkg;


-- ------------------------------------------------------------
-- 4. Identify old standalone functions and procedures
--    These are separate schema objects, not package routines.
-- ------------------------------------------------------------

PROMPT
PROMPT === 4A. OLD STANDALONE FUNCTIONS AND PROCEDURES ===

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
  AND (
      object_name LIKE 'FN\_%' ESCAPE '\'
      OR object_name LIKE 'PR\_%' ESCAPE '\'
  )
ORDER BY object_type, object_name;


-- ------------------------------------------------------------
-- 4B. Show packages that depend on old standalone objects
--     Review this output before dropping anything.
-- ------------------------------------------------------------

PROMPT
PROMPT === 4B. PACKAGE DEPENDENCIES ON STANDALONE OBJECTS ===

SELECT d.name AS dependent_object,
       d.type AS dependent_type,
       d.referenced_name AS old_object,
       d.referenced_type
FROM user_dependencies d
WHERE d.referenced_owner = USER
  AND d.referenced_type IN ('FUNCTION', 'PROCEDURE')
  AND d.referenced_name IN (
      SELECT object_name
      FROM user_objects
      WHERE object_type IN ('FUNCTION', 'PROCEDURE')
        AND (
            object_name LIKE 'FN\_%' ESCAPE '\'
            OR object_name LIKE 'PR\_%' ESCAPE '\'
        )
  )
  AND d.type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY d.referenced_name, d.name;


-- ------------------------------------------------------------
-- 4C. Drop old standalone Assignment 4 objects safely.
--     This block stops if any package depends on a candidate.
--     Review section 4A and ensure these are old Assignment 4
--     objects before running this section.
-- ------------------------------------------------------------

PROMPT
PROMPT === 4C. RETIRE OLD STANDALONE OBJECTS ===

DECLARE
    v_count NUMBER;
BEGIN
    -- Stop if a package still depends on any FN_% or PR_% object.
    SELECT COUNT(*)
    INTO v_count
    FROM user_dependencies d
    WHERE d.referenced_owner = USER
      AND d.referenced_type IN ('FUNCTION', 'PROCEDURE')
      AND d.type IN ('PACKAGE', 'PACKAGE BODY')
      AND d.referenced_name IN (
          SELECT object_name
          FROM user_objects
          WHERE object_type IN ('FUNCTION', 'PROCEDURE')
            AND (
                object_name LIKE 'FN\_%' ESCAPE '\'
                OR object_name LIKE 'PR\_%' ESCAPE '\'
            )
      );

    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'DROP cancelled: a package still depends on an old standalone object. Review section 4B.'
        );
    END IF;

    -- Drop only standalone functions/procedures with these prefixes.
    -- Confirm section 4A contains only old Assignment 4 objects.
    FOR r IN (
        SELECT object_name, object_type
        FROM user_objects
        WHERE object_type IN ('FUNCTION', 'PROCEDURE')
          AND (
              object_name LIKE 'FN\_%' ESCAPE '\'
              OR object_name LIKE 'PR\_%' ESCAPE '\'
          )
        ORDER BY object_type, object_name
    )
    LOOP
        IF r.object_type = 'FUNCTION' THEN
            EXECUTE IMMEDIATE
                'DROP FUNCTION "' || r.object_name || '"';
        ELSIF r.object_type = 'PROCEDURE' THEN
            EXECUTE IMMEDIATE
                'DROP PROCEDURE "' || r.object_name || '"';
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Dropped standalone ' || r.object_type || ': ' || r.object_name
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Standalone-object retirement completed.');
END;
/


-- ------------------------------------------------------------
-- 5. Final listing of package and standalone object status
-- ------------------------------------------------------------

PROMPT
PROMPT === 5. FINAL USER_OBJECTS LISTING ===

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN (
    'PACKAGE',
    'PACKAGE BODY',
    'FUNCTION',
    'PROCEDURE'
)
ORDER BY object_type, object_name;