-- ===========================================
-- SCRIPT  : 07_package_management.sql (Phase 5.2 DBA Package Management)
-- Purpose : Inspects package status, line counts, and dependencies;
--           recompiles registrar_pkg body; safely retires standalone
--           Assignment 4 routines; verifies final USER_OBJECTS state
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

-- -------------------------------------------
-- 1. Four Packages (Spec & Body): Status & Line Count
-- -------------------------------------------
SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON s.name = o.object_name
   AND s.type = o.object_type
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND o.object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- -------------------------------------------
-- 2. Dependencies on REG_CONSTANTS_PKG and REG_UTIL_PKG
-- -------------------------------------------
SELECT
    d.name AS dependent_name,
    d.type AS dependent_type,
    d.referenced_owner,
    d.referenced_name,
    d.referenced_type,
    d.dependency_type
FROM user_dependencies d
WHERE d.referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
  AND d.referenced_type = 'PACKAGE'
  AND d.type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY d.referenced_name, d.name, d.type;

-- -------------------------------------------
-- 3. Recompile REGISTRAR_PKG Body & Verify VALID Status
-- -------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

-- -------------------------------------------
-- 4. Check Standalone Assignment 4 Routines in USER_DEPENDENCIES
--    (Adjust object names if your Assignment 4 standalone routines
--     used different names in your schema.)
-- -------------------------------------------
SELECT
    d.referenced_name AS standalone_routine,
    d.referenced_type AS routine_type,
    d.name            AS dependent_object,
    d.type            AS dependent_type
FROM user_dependencies d
WHERE d.referenced_type IN ('FUNCTION', 'PROCEDURE')
  AND d.referenced_name IN (
      'ENROLL_STUDENT',
      'RECORD_SCORE',
      'RECALCULATE_GPA',
      'SEATS_LEFT',
      'LETTER_GRADE',
      'FORMAT_RWF',
      'STUDENT_NAME',
      'TUITION_FOR_STUDENT',
      'PRINT_TRANSCRIPT',
      'COURSE_REPORT'
  )
ORDER BY d.referenced_name, d.name, d.type;

-- -------------------------------------------
-- 5. Retire Standalone Assignment 4 Functions & Procedures
-- -------------------------------------------
BEGIN
    FOR r_obj IN (
        SELECT object_name, object_type
          FROM user_objects
         WHERE object_type IN ('FUNCTION', 'PROCEDURE')
           AND object_name IN (
               'ENROLL_STUDENT',
               'RECORD_SCORE',
               'RECALCULATE_GPA',
               'SEATS_LEFT',
               'LETTER_GRADE',
               'FORMAT_RWF',
               'STUDENT_NAME',
               'TUITION_FOR_STUDENT',
               'PRINT_TRANSCRIPT',
               'COURSE_REPORT'
           )
         ORDER BY object_type, object_name
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || r_obj.object_type || ' ' || r_obj.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r_obj.object_type || ': ' || r_obj.object_name);
    END LOOP;
END;
/

-- -------------------------------------------
-- 6. Final USER_OBJECTS Listing
-- -------------------------------------------
SELECT
    object_name,
    object_type,
    status,
    last_ddl_time
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE', 'TABLE', 'SEQUENCE')
ORDER BY object_type, object_name;