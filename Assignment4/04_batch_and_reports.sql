
-- INSY 8311
-- ASSIGNMENT 4
-- PHASE 3: BATCH PROCESSING AND REPORTS
-- Student: Ishimwe Vanessa
-- Student ID: 27968

SET SERVEROUTPUT ON;

-- TEST 1: GPA RECALCULATION WITH DEFAULT MINIMUM

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('TEST 1: DEFAULT GPA RECALCULATION');
    DBMS_OUTPUT.PUT_LINE('================================');

    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- TEST 2: GPA RECALCULATION WITH MINIMUM OF THREE

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('TEST 2: MINIMUM THREE GRADED COURSES');
    DBMS_OUTPUT.PUT_LINE('================================');

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- TEST 3: COMPUTER SCIENCE COURSE REPORT

BEGIN
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('TEST 3: COMPUTER SCIENCE REPORT');
    DBMS_OUTPUT.PUT_LINE('================================');

    pr_course_report('Computer Science');
END;
/

-- TEST 4: ENGLISH COURSE REPORT USING NAMED NOTATION

BEGIN
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('TEST 4: ENGLISH REPORT');
    DBMS_OUTPUT.PUT_LINE('================================');

    pr_course_report(
        p_department => 'English'
    );
END;
/

-- TEST 5: REPORT FOR ALL DEPARTMENTS

BEGIN
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('TEST 5: ALL DEPARTMENTS REPORT');
    DBMS_OUTPUT.PUT_LINE('================================');

    pr_course_report;
END;
/

-- TEST 6: VERIFY PROCEDURE STATUS

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_name;

-- TEST 7: VERIFY COMPILATION ERRORS

SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY name, sequence;

PROMPT ALL PHASE 3 TESTS COMPLETED.





