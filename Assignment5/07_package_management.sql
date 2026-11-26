SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 6 | Package management script for the database administrator
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================

-- 1. The four packages (specification and body) with status and number of source lines
SELECT o.object_name, o.object_type, o.status,
(SELECT COUNT(*) FROM user_source s
WHERE s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM  user_objects o
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY o.object_name, o.object_type;

-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
  AND  referenced_owner = USER
ORDER  BY referenced_name, name, type;

-- 3. Recompile the registrar_pkg body and show that it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG';

-- 4. Retire the old standalone objects: first show that no package still uses them (expected: no rows)
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
  AND  referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
'FN_CAN_ENROLL', 'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
'PR_COURSE_REPORT');

-- 5. Drop them (only the ones that exist, so the script also runs on a fresh database)
BEGIN
FOR r IN (SELECT object_type, object_name
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
 AND object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
'FN_CAN_ENROLL', 'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
'PR_COURSE_REPORT'))
LOOP
EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
END LOOP;
END;
/

-- 6. List USER_OBJECTS again
SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;