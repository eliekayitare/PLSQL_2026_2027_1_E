-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0
-- Script  : 07_package_management.sql   (Phase 5.2, for the DBA)
-- Purpose : inspect, recompile and clean up the module
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name       FORMAT A22
COLUMN object_type       FORMAT A14
COLUMN name              FORMAT A22
COLUMN type              FORMAT A14
COLUMN referenced_name   FORMAT A22
COLUMN referenced_type   FORMAT A14

-- ---------------------------------------------------------------------
-- 1. The four packages (specification and body): status and source lines
-- ---------------------------------------------------------------------
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type)  AS source_lines
FROM   user_objects o
WHERE  o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
AND    o.object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER  BY o.object_name, o.object_type;

-- ---------------------------------------------------------------------
-- 2. Which programs depend on reg_constants_pkg and reg_util_pkg
-- ---------------------------------------------------------------------
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  referenced_owner = USER
AND    referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER  BY referenced_name, name, type;

-- ---------------------------------------------------------------------
-- 3. Recompile the body of registrar_pkg and show that it is still VALID
-- ---------------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status, last_ddl_time
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- 4. Retire the standalone Assignment 4 functions and procedures
-- ---------------------------------------------------------------------
-- 4a. Does any object OUTSIDE the old set still use an old object?
--     Expected: no rows selected (the packages do not call the old objects).
SELECT d.name, d.type, d.referenced_name, d.referenced_type
FROM   user_dependencies d
WHERE  d.referenced_owner = USER
AND    d.referenced_type IN ('FUNCTION', 'PROCEDURE')
AND    d.referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                             'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                             'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                             'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                             'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
AND    d.name NOT IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                      'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                      'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                      'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                      'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER  BY d.name;

-- 4b. DROP them. The block stops (nothing is dropped) if step 4a would have
--     returned a row, and it works again on a database where the old
--     objects are already gone.
DECLARE
  v_users   NUMBER;
  v_dropped NUMBER := 0;
BEGIN
  SELECT COUNT(*)
  INTO   v_users
  FROM   user_dependencies d
  WHERE  d.referenced_owner = USER
  AND    d.referenced_type IN ('FUNCTION', 'PROCEDURE')
  AND    d.referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                               'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                               'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                               'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                               'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
  AND    d.name NOT IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                        'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                        'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                        'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                        'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

  IF v_users > 0 THEN
    DBMS_OUTPUT.PUT_LINE('STOP: ' || v_users || ' object(s) still use the old routines. Nothing dropped.');
    RETURN;
  END IF;

  FOR o IN (SELECT object_type, object_name
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                   'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                                   'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                   'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                                   'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
            ORDER  BY object_type, object_name)
  LOOP
    EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || o.object_type || ' ' || o.object_name);
    v_dropped := v_dropped + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE(v_dropped || ' old object(s) dropped.');
END;
/

-- 4c. Final list: the standalone functions and procedures left in the schema
--     (the old twelve must be gone; the four packages remain)
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER  BY object_name, object_type;
