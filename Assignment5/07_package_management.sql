-- =========================================================
-- ASSIGNMENT 5 - PHASE 5
-- FILE: 07_package_management.sql
-- PURPOSE: Package inspection, dependencies and cleanup
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- 1. LIST THE FOUR PACKAGES AND THEIR STATUS
-- =========================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;

-- =========================================================
-- 2. COUNT SOURCE LINES FOR EACH PACKAGE SPECIFICATION
--    AND PACKAGE BODY
-- =========================================================

SELECT name,
       type,
       COUNT(*) AS source_lines
FROM user_source
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
GROUP BY name, type
ORDER BY name, type;

-- =========================================================
-- 3. SHOW PACKAGE DEPENDENCIES ON THE CONSTANTS PACKAGE
--    AND UTILITY PACKAGE
-- =========================================================

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY referenced_name, name;

-- =========================================================
-- 4. RECOMPILE REGISTRAR PACKAGE BODY
-- =========================================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

-- Verify its status.
SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- =========================================================
-- 5. CHECK THAT NO PACKAGE DEPENDS ON OLD STANDALONE
--    ASSIGNMENT 4 ROUTINES
-- =========================================================

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION', 'PROCEDURE')
  AND referenced_name IN (
      'FN_CAN_ENROLL',
      'FN_LETTER_GRADE',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_STUDENT_NAME',
      'PR_COURSE_REPORT',
      'PR_ENROLL_STUDENT',
      'PR_LOG_ACTION',
      'PR_RECALCULATE_ALL_GPAs',
      'PR_RECALCULATE_GPA',
      'PR_RECORD_SCORE',
      'PR_ROUND_SCORE'
  )
ORDER BY referenced_name, name;

-- =========================================================
-- 6. DROP OLD STANDALONE ASSIGNMENT 4 ROUTINES
--    Only drop an object if it exists and no package
--    depends on it.
-- =========================================================

DECLARE
    TYPE t_object_list IS TABLE OF VARCHAR2(30);

    v_functions t_object_list := t_object_list(
        'FN_CAN_ENROLL',
        'FN_LETTER_GRADE',
        'FN_SEATS_LEFT',
        'FN_STUDENT_AVERAGE',
        'FN_STUDENT_NAME'
    );

    v_procedures t_object_list := t_object_list(
        'PR_COURSE_REPORT',
        'PR_ENROLL_STUDENT',
        'PR_LOG_ACTION',
        'PR_RECALCULATE_ALL_GPAs',
        'PR_RECALCULATE_GPA',
        'PR_RECORD_SCORE',
        'PR_ROUND_SCORE'
    );

    v_count NUMBER;
BEGIN
    -- Drop old standalone functions.
    FOR i IN 1 .. v_functions.COUNT LOOP

        SELECT COUNT(*)
        INTO v_count
        FROM user_objects
        WHERE object_name = v_functions(i)
          AND object_type = 'FUNCTION';

        IF v_count > 0 THEN

            SELECT COUNT(*)
            INTO v_count
            FROM user_dependencies
            WHERE referenced_name = v_functions(i)
              AND referenced_type = 'FUNCTION'
              AND type = 'PACKAGE';

            IF v_count = 0 THEN
                EXECUTE IMMEDIATE
                    'DROP FUNCTION ' || v_functions(i);

                DBMS_OUTPUT.PUT_LINE(
                    'Dropped function: ' || v_functions(i)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Skipped function (package dependency): ' ||
                    v_functions(i)
                );
            END IF;

        END IF;
    END LOOP;

    -- Drop old standalone procedures.
    FOR i IN 1 .. v_procedures.COUNT LOOP

        SELECT COUNT(*)
        INTO v_count
        FROM user_objects
        WHERE object_name = v_procedures(i)
          AND object_type = 'PROCEDURE';

        IF v_count > 0 THEN

            SELECT COUNT(*)
            INTO v_count
            FROM user_dependencies
            WHERE referenced_name = v_procedures(i)
              AND referenced_type = 'PROCEDURE'
              AND type = 'PACKAGE';

            IF v_count = 0 THEN
                EXECUTE IMMEDIATE
                    'DROP PROCEDURE ' || v_procedures(i);

                DBMS_OUTPUT.PUT_LINE(
                    'Dropped procedure: ' || v_procedures(i)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Skipped procedure (package dependency): ' ||
                    v_procedures(i)
                );
            END IF;

        END IF;
    END LOOP;
END;
/

-- =========================================================
-- 7. FINAL OBJECT LIST
-- =========================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN (
    'FUNCTION',
    'PROCEDURE',
    'PACKAGE',
    'PACKAGE BODY'
)
ORDER BY object_type, object_name;

-- =========================================================
-- END OF PACKAGE MANAGEMENT
-- =========================================================