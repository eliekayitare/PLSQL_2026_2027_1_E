-- Phase 5.2 | DBA package management and retirement of Assignment 4 standalone objects.
SET SERVEROUTPUT ON
PROMPT === PACKAGE STATUS AND SOURCE LINE COUNTS ===
SELECT o.object_name,o.object_type,o.status,
       (SELECT COUNT(*) FROM user_source s WHERE s.name=o.object_name AND s.type=o.object_type) source_lines
FROM user_objects o
WHERE o.object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
  AND o.object_type IN ('PACKAGE','PACKAGE BODY') ORDER BY o.object_name,o.object_type;

PROMPT === PACKAGE DEPENDENCIES ===
SELECT name,type,referenced_name,referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
ORDER BY name,referenced_name;

PROMPT === RECOMPILE REGISTRAR PACKAGE BODY ===
ALTER PACKAGE registrar_pkg COMPILE BODY;
SELECT object_name,object_type,status FROM user_objects
WHERE object_name='REGISTRAR_PKG' ORDER BY object_type;

PROMPT === CHECK DEPENDENCIES BEFORE RETIRING ASSIGNMENT 4 ROUTINES ===
SELECT name,type,referenced_name,referenced_type
FROM user_dependencies
WHERE referenced_name IN ('FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT','FN_STUDENT_AVERAGE',
 'FN_CAN_ENROLL','PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT','PR_RECORD_SCORE',
 'PR_RECALCULATE_GPA','PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT')
ORDER BY referenced_name,name;
-- Review the dependency output first. The following DROP statements are guarded and
-- should be run only after confirming no remaining object depends on these legacy routines.
BEGIN
  FOR r IN (SELECT object_name,object_type FROM user_objects
    WHERE (object_type='FUNCTION' AND object_name IN ('FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT','FN_STUDENT_AVERAGE','FN_CAN_ENROLL'))
       OR (object_type='PROCEDURE' AND object_name IN ('PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT','PR_RECORD_SCORE','PR_RECALCULATE_GPA','PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT')))
  LOOP
    DECLARE n NUMBER;
    BEGIN
      SELECT COUNT(*) INTO n FROM user_dependencies WHERE referenced_name=r.object_name;
      IF n=0 THEN EXECUTE IMMEDIATE 'DROP '||r.object_type||' '||r.object_name;
      ELSE DBMS_OUTPUT.PUT_LINE('NOT DROPPED (dependencies remain): '||r.object_name); END IF;
    END;
  END LOOP;
END;
/
PROMPT === FINAL USER OBJECTS ===
SELECT object_name,object_type,status FROM user_objects ORDER BY object_type,object_name;
