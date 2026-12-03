-- ======================================================================
-- SCRIPT  : 07_package_management.sql 
-- Purpose : DBA checks for Registrar Module 2.0: status, size,
--           dependencies, recompile, and retiring the old
--           standalone Assignment 4 routines
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================
SET LINESIZE 200
SET PAGESIZE 100

-- 1. The four packages: status and number of source lines

SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE  s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;

-- 2. Who depends on reg_constants_pkg and reg_util_pkg

SELECT referenced_name AS used_package,
       name            AS depends_object,
       type            AS depends_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
AND    name <> referenced_name
ORDER BY referenced_name, name, type;

-- 3. Recompile the body of registrar_pkg and check it is still VALID

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- 4a. Does any package still use an old standalone function or procedure?
--     Expected: no rows selected

SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE');

-- 4b. The old objects that will be dropped 

SELECT 'DROP ' || object_type || ' ' || object_name || ';' AS drop_command
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type DESC, object_name;

-- 4c. DROP the old Assignment 4 routines (skips any that do not exist)

SET SERVEROUTPUT ON
DECLARE
  TYPE t_list IS TABLE OF VARCHAR2(60);
  v_old t_list := t_list(
    'PROCEDURE PR_COURSE_REPORT',
    'PROCEDURE PR_ENROLL_STUDENT',
    'PROCEDURE PR_LOG_ACTION',
    'PROCEDURE PR_RECALCULATE_ALL_GPAS',
    'PROCEDURE PR_RECALCULATE_GPA',
    'PROCEDURE PR_RECORD_SCORE',
    'PROCEDURE PR_ROUND_SCORE',
    'FUNCTION FN_CAN_ENROLL',
    'FUNCTION FN_LETTER_GRADE',
    'FUNCTION FN_SEATS_LEFT',
    'FUNCTION FN_STUDENT_AVERAGE',
    'FUNCTION FN_STUDENT_NAME');
BEGIN
  FOR i IN 1 .. v_old.COUNT LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP ' || v_old(i);
      DBMS_OUTPUT.PUT_LINE('Dropped: ' || v_old(i));
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = -4043 THEN
          DBMS_OUTPUT.PUT_LINE('Not found, skipped: ' || v_old(i));
        ELSE
          RAISE;
        END IF;
    END;
  END LOOP;
END;
/

-- 4d. Objects after the clean-up

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;