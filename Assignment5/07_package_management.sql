-- Phase 5: inspect, recompile and retire the old Assignment 4 routines.
-- Author: Ngarambe Owen Bruno | ID: 28038
-- Run after 06. DDL commits, so finish the test rollback first.
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 220;
SET PAGESIZE 100;

PROMPT Package specifications, bodies and source line counts
SELECT o.object_name, o.object_type, o.status, COUNT(s.line) AS source_lines
FROM user_objects o LEFT JOIN user_source s
  ON s.name = o.object_name AND s.type = o.object_type
WHERE o.object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
  AND o.object_type IN ('PACKAGE','PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status ORDER BY o.object_name, o.object_type;

PROMPT Dependencies on the shared constants and utilities
SELECT name, type, referenced_name, referenced_type FROM user_dependencies
WHERE type IN ('PACKAGE','PACKAGE BODY')
  AND referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
ORDER BY name, type, referenced_name;

ALTER PACKAGE registrar_pkg COMPILE BODY;
SHOW ERRORS PACKAGE BODY registrar_pkg
SELECT object_name, object_type, status FROM user_objects
WHERE object_name = 'REGISTRAR_PKG' ORDER BY object_type;

PROMPT Dependencies on old standalone routines: must return no rows
SELECT name, type, referenced_name, referenced_type FROM user_dependencies
WHERE type IN ('PACKAGE','PACKAGE BODY') AND referenced_owner = USER
  AND referenced_name IN (
    'FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT','FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL','PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE','PR_RECALCULATE_GPA','PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT')
ORDER BY name, referenced_name;

DECLARE
  l_valid NUMBER;
  l_dependencies NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_valid FROM user_objects
  WHERE object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
    AND object_type IN ('PACKAGE','PACKAGE BODY') AND status = 'VALID';
  SELECT COUNT(*) INTO l_dependencies FROM user_dependencies
  WHERE type IN ('PACKAGE','PACKAGE BODY') AND referenced_owner = USER
    AND referenced_name IN (
      'FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT','FN_STUDENT_AVERAGE',
      'FN_CAN_ENROLL','PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT',
      'PR_RECORD_SCORE','PR_RECALCULATE_GPA','PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT');
  IF l_valid <> 7 OR l_dependencies <> 0 THEN
    RAISE_APPLICATION_ERROR(-20007, 'Retirement stopped: check package validity/dependencies');
  END IF;
  -- Only retire the named Assignment 4 objects. Missing objects are skipped.
  FOR r IN (
    SELECT object_name, object_type FROM user_objects
    WHERE object_type IN ('FUNCTION','PROCEDURE') AND object_name IN (
      'FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT','FN_STUDENT_AVERAGE',
      'FN_CAN_ENROLL','PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT',
      'PR_RECORD_SCORE','PR_RECALCULATE_GPA','PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT')
    ORDER BY object_type, object_name
  ) LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Retired ' || r.object_type || ' ' || r.object_name);
  END LOOP;
END;
/

SELECT object_name, object_type, status FROM user_objects
WHERE object_type IN ('PACKAGE','PACKAGE BODY','FUNCTION','PROCEDURE')
ORDER BY object_type, object_name;
SELECT name, type, line, position, text FROM user_errors
WHERE name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER BY name, type, sequence;
