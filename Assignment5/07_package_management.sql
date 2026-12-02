-- ===========================================
-- SCRIPT  : 07_package_management.sql
-- Purpose : Phase 5.2 - status, size and dependencies of the
--           four packages, recompilation, and retirement of the
--           Assignment 4 standalone routines
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

PROMPT ===== 1. The four packages: status and source lines =====
SELECT o.object_name, o.object_type, o.status, o.last_ddl_time,
       (SELECT COUNT(*) FROM user_source s
        WHERE s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM user_objects o
WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;

PROMPT ===== 2. Who depends on reg_constants_pkg and reg_util_pkg =====
SELECT name, type, referenced_name, referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name, type;

PROMPT ===== 3. Recompile registrar_pkg body =====
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status, last_ddl_time
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG';

PROMPT ===== 4a. Old Assignment 4 routines still in the schema =====
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                      'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                      'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                      'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                      'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER BY object_type, object_name;

PROMPT ===== 4b. Objects that reference them (no PACKAGE / PACKAGE BODY may appear) =====
SELECT name, type, referenced_name
FROM user_dependencies
WHERE referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                          'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                          'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                          'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                          'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER BY referenced_name, name;

SELECT COUNT(*) AS packages_using_old_routines
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                          'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                          'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                          'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                          'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

PROMPT ===== 4c. Drop the old routines =====
DECLARE
  TYPE t_names IS TABLE OF VARCHAR2(128);
  v_names t_names := t_names('PR_COURSE_REPORT', 'PR_RECALCULATE_ALL_GPAS',
                             'PR_RECALCULATE_GPA', 'PR_RECORD_SCORE',
                             'PR_ENROLL_STUDENT', 'PR_ROUND_SCORE', 'PR_LOG_ACTION',
                             'FN_CAN_ENROLL', 'FN_STUDENT_AVERAGE', 'FN_SEATS_LEFT',
                             'FN_LETTER_GRADE', 'FN_STUDENT_NAME');
  v_type  user_objects.object_type%TYPE;
BEGIN
  FOR i IN 1 .. v_names.COUNT LOOP
    BEGIN
      SELECT object_type INTO v_type
      FROM user_objects
      WHERE object_name = v_names(i)
        AND object_type IN ('FUNCTION', 'PROCEDURE');
      EXECUTE IMMEDIATE 'DROP ' || v_type || ' ' || v_names(i);
      DBMS_OUTPUT.PUT_LINE('Dropped ' || v_type || ' ' || v_names(i));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(v_names(i) || ' not found - nothing to drop');
    END;
  END LOOP;
END;
/

PROMPT ===== 4d. USER_OBJECTS after the clean-up =====
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;
