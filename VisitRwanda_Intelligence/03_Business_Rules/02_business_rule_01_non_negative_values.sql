/* ============================================================
   RULE 1: NON-NEGATIVE VISITOR NUMBERS
   ============================================================ */

CREATE OR REPLACE PROCEDURE PR_VALIDATE_VISITOR_NUMBERS (
    P_RWANDAN_RESIDENTS_NUMBER IN NUMBER,
    P_FOREIGN_RESIDENTS_NUMBER IN NUMBER,
    P_FOREIGN_VISITS_NUMBER IN NUMBER,
    P_TOTAL_VISITORS IN NUMBER
)
AS
BEGIN
    IF P_RWANDAN_RESIDENTS_NUMBER < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Rwandan residents number cannot be negative.'
        );
    END IF;

    IF P_FOREIGN_RESIDENTS_NUMBER < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'Foreign residents number cannot be negative.'
        );
    END IF;

    IF P_FOREIGN_VISITS_NUMBER < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'Foreign visits number cannot be negative.'
        );
    END IF;

    IF P_TOTAL_VISITORS < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20004,
            'Total visitors cannot be negative.'
        );
    END IF;
END;
/

-- Confirm procedure compilation
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'PR_VALIDATE_VISITOR_NUMBERS';


/* ============================================================
   RULE 1 TESTS
   ============================================================ */

SET SERVEROUTPUT ON;

-- Test 1: Positive values
BEGIN
    PR_VALIDATE_VISITOR_NUMBERS(1000, 500, 300, 1800);
    DBMS_OUTPUT.PUT_LINE('TEST 1 PASSED: Positive values accepted.');
END;
/

-- Test 2: NULL values
BEGIN
    PR_VALIDATE_VISITOR_NUMBERS(NULL, 500, NULL, 500);
    DBMS_OUTPUT.PUT_LINE('TEST 2 PASSED: NULL values accepted.');
END;
/

-- Test 3: Negative Rwandan residents
BEGIN
    PR_VALIDATE_VISITOR_NUMBERS(-10, 500, 300, 790);
    DBMS_OUTPUT.PUT_LINE('TEST 3 FAILED: Negative value accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20001 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 3 PASSED: Negative Rwandan residents rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 3 FAILED: ' || SQLERRM);
        END IF;
END;
/

-- Test 4: Negative foreign residents
BEGIN
    PR_VALIDATE_VISITOR_NUMBERS(1000, -10, 300, 1290);
    DBMS_OUTPUT.PUT_LINE('TEST 4 FAILED: Negative value accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20002 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 4 PASSED: Negative foreign residents rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 4 FAILED: ' || SQLERRM);
        END IF;
END;
/

-- Test 5: Negative foreign visits
BEGIN
    PR_VALIDATE_VISITOR_NUMBERS(1000, 500, -10, 1490);
    DBMS_OUTPUT.PUT_LINE('TEST 5 FAILED: Negative value accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20003 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 5 PASSED: Negative foreign visits rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 5 FAILED: ' || SQLERRM);
        END IF;
END;
/

-- Test 6: Negative total visitors
BEGIN
    PR_VALIDATE_VISITOR_NUMBERS(1000, 500, 300, -10);
    DBMS_OUTPUT.PUT_LINE('TEST 6 FAILED: Negative value accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20004 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 6 PASSED: Negative total visitors rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 6 FAILED: ' || SQLERRM);
        END IF;
END;
/

/*
RULE 1 FINAL RESULT:
Procedure compiled successfully.
Positive values test: PASSED.
NULL values test: PASSED.
All four negative-value tests: PASSED.

LIMITATION:
The procedure must be called by controlled data operations.
Revenue and expenditure cannot currently be validated because
the project schema has no corresponding columns.
*/