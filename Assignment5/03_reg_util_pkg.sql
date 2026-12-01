-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared functions for grades, score rounding,
--           student names, available seats, and RWF formatting
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS
    -- Oracle resolves student_name by the number of arguments.
    -- It resolves seats_left by the argument type (NUMBER or VARCHAR2).
    -- Two overloads with the same name and a single NUMBER parameter
    -- cannot be distinguished by the type or number of arguments.

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- Converts p_score to a letter grade using the shared boundaries (R6).
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
            WHEN p_score IS NULL THEN NULL
            WHEN p_score >= reg_constants_pkg.c_grade_a_min
                THEN reg_constants_pkg.c_grade_a
            WHEN p_score >= reg_constants_pkg.c_grade_b_min
                THEN reg_constants_pkg.c_grade_b
            WHEN p_score >= reg_constants_pkg.c_grade_c_min
                THEN reg_constants_pkg.c_grade_c
            WHEN p_score >= reg_constants_pkg.c_grade_d_min
                THEN reg_constants_pkg.c_grade_d
            ELSE reg_constants_pkg.c_grade_f
        END;
    END letter_grade;

    -- Rounds p_score to the nearest score step (R5).
    -- The registrar package will validate the score range before saving.
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;

    -- Finds the student by p_student_id and returns the formatted name.
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first_name, v_last_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN student_name(v_first_name, v_last_name);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- Combines p_first_name and p_last_name in proper case.
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(TRIM(p_first_name) || ' ' || TRIM(p_last_name)));
    END student_name;

    -- Finds capacity minus Active enrollments for p_course_id (R3).
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_active_status enrollments.status%TYPE :=
            reg_constants_pkg.c_enrollment_active;
        v_seats_left NUMBER;
    BEGIN
        SELECT c.max_students - COUNT(e.enrollment_id)
        INTO v_seats_left
        FROM courses c
        LEFT JOIN enrollments e
            ON e.course_id = c.course_id
           AND e.status = v_active_status
        WHERE c.course_id = p_course_id
        GROUP BY c.course_id, c.max_students;

        RETURN v_seats_left;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Finds the ID for p_course_code and calls the NUMBER overload (R3).
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Formats p_amount as whole Rwandan francs with comma separators.
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999G999G999G999G990',
            'NLS_NUMERIC_CHARACTERS = ''.,'''
        );
    END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg
-- Display settings for the Phase 2 test output
SET LINESIZE 160
SET PAGESIZE 50

COLUMN course_code      FORMAT A11
COLUMN letter_grade     FORMAT A12
COLUMN name_by_id       FORMAT A22
COLUMN name_by_parts    FORMAT A22
COLUMN formatted_amount FORMAT A18

-- Verify all seven function versions in one SELECT using lab data.
SELECT e.enrollment_id,
       c.course_code,
       e.score,
       reg_util_pkg.letter_grade(e.score) AS letter_grade,
       reg_util_pkg.round_score(e.score) AS rounded_score,
       reg_util_pkg.student_name(s.student_id) AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
       reg_util_pkg.format_rwf(1500000) AS formatted_amount
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
ORDER BY e.enrollment_id
FETCH FIRST 5 ROWS ONLY;