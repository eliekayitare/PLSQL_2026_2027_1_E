-- ============================================================
-- Function: fn_letter_grade
-- Student 1: Djamaladine Salim | ID: 25962
-- ============================================================

CREATE OR REPLACE FUNCTION fn_letter_grade (
p_score IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
-- Return NULL when no score is provided.
IF p_score IS NULL THEN
RETURN NULL;

-- Assign grade A for scores of 90 or above.
ELSIF p_score >= 90 THEN
    RETURN 'A';

-- Assign grade B for scores from 80 to below 90.
ELSIF p_score >= 80 THEN
    RETURN 'B';

-- Assign grade C for scores from 70 to below 80.
ELSIF p_score >= 70 THEN
    RETURN 'C';

-- Assign grade D for scores from 60 to below 70.
ELSIF p_score >= 60 THEN
    RETURN 'D';

-- Assign grade F for scores below 60.
ELSE
    RETURN 'F';
END IF;
END fn_letter_grade;
/


-- Test 1: Grade A
SELECT fn_letter_grade(95) AS GRADE FROM DUAL;

-- Test 2: Grade B
SELECT fn_letter_grade(85) AS GRADE FROM DUAL;

-- Test 3: Grade C
SELECT fn_letter_grade(75) AS GRADE FROM DUAL;

-- Test 4: Grade D
SELECT fn_letter_grade(65) AS GRADE FROM DUAL;

-- Test 5: Grade F
SELECT fn_letter_grade(45) AS GRADE FROM DUAL;

-- Test 6: NULL score
SELECT fn_letter_grade(NULL) AS GRADE FROM DUAL;


SELECT OBJECT_NAME, STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'FUNCTION'
  AND OBJECT_NAME = 'FN_LETTER_GRADE';