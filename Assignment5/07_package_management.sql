-- ============================================================================
-- PACKAGE :07_package_management.sql
-- Purpose : Purpose: Phase 5.2 - Database Management & Object Cleanup Script
-- Author  : Dukuze Hubert Tobi | ID: 29673
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 150;
COLUMN object_name FORMAT A30;
COLUMN object_type FORMAT A20;
COLUMN status FORMAT A10;
COLUMN referenced_name FORMAT A30;

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================================');
    DBMS_OUTPUT.PUT_LINE('1. Listing all package specifications and bodies with status and line counts');
    DBMS_OUTPUT.PUT_LINE('============================================================================');
END;
/

SELECT o.object_name, 
       o.object_type, 
       o.status,
       (SELECT COUNT(*) 
          FROM USER_SOURCE s 
         WHERE s.name = o.object_name 
           AND s.type = o.object_type) AS source_lines
  FROM USER_OBJECTS o
 WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
   AND (o.object_name LIKE 'REG_%' OR o.object_name IN ('REGISTRAR_PKG', 'REPORT_PKG'))
 ORDER BY o.object_name, o.object_type;

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================================');
    DBMS_OUTPUT.PUT_LINE('2. Showing package dependencies on reg_constants_pkg and reg_util_pkg');
    DBMS_OUTPUT.PUT_LINE('============================================================================');
END;
/

SELECT name AS dependent_object, 
       type AS dependent_type, 
       referenced_name, 
       referenced_type
  FROM USER_DEPENDENCIES
 WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
   AND type IN ('PACKAGE', 'PACKAGE BODY')
 ORDER BY referenced_name, name;

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================================');
    DBMS_OUTPUT.PUT_LINE('3. Recompiling registrar_pkg body and verifying status');
    DBMS_OUTPUT.PUT_LINE('============================================================================');
END;
/

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
  FROM USER_OBJECTS
 WHERE object_name = 'REGISTRAR_PKG';

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================================');
    DBMS_OUTPUT.PUT_LINE('4. Checking dependencies on old standalone Assignment 4 routines');
    DBMS_OUTPUT.PUT_LINE('============================================================================');
END;
/

SELECT name, type, referenced_name, referenced_type
  FROM USER_DEPENDENCIES
 WHERE referenced_name IN (
       'ENROLL_STUDENT', 'RECORD_SCORE', 'RECALCULATE_GPA', 
       'CAN_ENROLL', 'LOG_ACTION', 'TUTION_FOR_STUDENT', 
       'STUDENT_TRANSCRIPT', 'COURSE_REPORT', 'SEATS_LEFT', 'LETTER_GRADE'
   );

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================================');
    DBMS_OUTPUT.PUT_LINE('5. Retiring (Dropping) old standalone Assignment 4 routines safely');
    DBMS_OUTPUT.PUT_LINE('============================================================================');
END;
/

-- Drop old standalone functions and procedures if they still exist in the schema
BEGIN
    FOR r IN (SELECT object_name, object_type 
                FROM USER_OBJECTS 
               WHERE object_type IN ('PROCEDURE', 'FUNCTION')
                 AND object_name NOT IN ('REGISTRAR_PKG', 'REG_UTIL_PKG', 'REG_CONSTANTS_PKG', 'REPORT_PKG')) 
    LOOP
        BEGIN
            IF r.object_type = 'PROCEDURE' THEN
                EXECUTE IMMEDIATE 'DROP PROCEDURE ' || r.object_name;
                DBMS_OUTPUT.PUT_LINE('Dropped old procedure: ' || r.object_name);
            ELSIF r.object_type = 'FUNCTION' THEN
                EXECUTE IMMEDIATE 'DROP FUNCTION ' || r.object_name;
                DBMS_OUTPUT.PUT_LINE('Dropped old function: ' || r.object_name);
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                NULL; -- Ignore if object already dropped or tied to dependencies
        END;
    END LOOP;
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================================');
    DBMS_OUTPUT.PUT_LINE('6. Final Object List in Schema (User Objects Summary)');
    DBMS_OUTPUT.PUT_LINE('============================================================================');
END;
/

SELECT object_type, status, COUNT(*) AS object_count
  FROM USER_OBJECTS
 GROUP BY object_type, status
 ORDER BY object_type;
```[cite: 8, 15]