-- ============================================================
-- AUCA REGISTRAR MODULE
-- INSY 8311 - ASSIGNMENT 4
-- Student: Umwali Keza Kenia
-- Student ID: 29079
--
-- PHASE 1 - HELPER FUNCTIONS
-- ============================================================


-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
        RETURN 'A';
    ELSIF p_score >= 80 THEN
        RETURN 'B';
    ELSIF p_score >= 70 THEN
        RETURN 'C';
    ELSIF p_score >= 60 THEN
        RETURN 'D';
    ELSE
        RETURN 'F';
    END IF;
END;
/

-- ===========================================
-- TEST: fn_letter_grade with existing scores
-- Purpose: Verify letter grade conversion
--          using actual enrollment scores.
-- ===========================================

SELECT
    score,
    fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE score IS NOT NULL
FETCH FIRST 10 ROWS ONLY;

-- ===========================================
-- TEST: fn_letter_grade with NULL input
-- Purpose: Verify that the function returns
--          NULL when the input score is NULL.
-- ===========================================

SELECT fn_letter_grade(NULL) AS null_test
FROM dual;