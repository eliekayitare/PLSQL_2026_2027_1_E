-- ============================================================
-- AUCA REGISTRAR MODULE
-- INSY 8311 - ASSIGNMENT 4
-- Student: Umwali Keza Kenia
-- Student ID: 29079
--
-- PHASE 1 - HELPER FUNCTIONS
-- ============================================================


-- ===========================================
-- PHASE 1 - 1.1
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

-- ===========================================
-- PHASE 1 - 1.2
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (first and last name),
--           or 'Unknown student' if not found
-- Rules   : No data modification
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_student_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- ===========================================
-- TEST: fn_student_name with existing students
-- Purpose: Verify that the function returns
--          students' first and last names.
-- ===========================================

SELECT
    student_id,
    fn_student_name(student_id) AS student_name
FROM students
FETCH FIRST 10 ROWS ONLY;

-- ===========================================
-- TEST: fn_student_name with unknown student
-- Purpose: Verify that the function returns
--          'Unknown student' for an invalid ID.
-- ===========================================

SELECT fn_student_name(999999) AS student_name
FROM dual;