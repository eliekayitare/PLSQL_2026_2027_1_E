
CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS
    -- Oracle resolves overloaded routines by parameter count and data types;
    -- two versions taking a single NUMBER would collide during overload resolution.

    /*
    Purpose: Convert numeric score to letter grade (R6)
    Parameters: p_score IN NUMBER
    Rules: R6
    */
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN
            RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN
            RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN
            RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;

    /*
    Purpose: Round score to nearest step (R5)
    Parameters: p_score IN NUMBER
    Rules: R5
    */
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    END round_score;

    /*
    Purpose: Return formatted student full name by ID
    Parameters: p_student_id IN NUMBER
    Rules: None
    */
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first, v_last
        FROM students
        WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    /*
    Purpose: Format trimmed proper-case name from first and last name
    Parameters: p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    Rules: None
    */
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
    END student_name;

    /*
    Purpose: Compute remaining seats for a course by ID (R3)
    Parameters: p_course_id IN NUMBER
    Rules: R3
    */
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students courses.max_students%TYPE;
        v_active_cnt   NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active_cnt
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_status_active;

        RETURN v_max_students - v_active_cnt;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    /*
    Purpose: Compute remaining seats by course code via ID overload (R3)
    Parameters: p_course_code IN VARCHAR2
    Rules: R3
    */
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    /*
    Purpose: Format RWF currency amount
    Parameters: p_amount IN NUMBER
    Rules: R10
    */
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN 'RWF 0';
        END IF;
        RETURN 'RWF ' || TO_CHAR(ROUND(p_amount), 'FM999,999,999,990');
    END format_rwf;
END reg_util_pkg;
/

-- Proof query calling functions on real rows
SELECT
    e.enrollment_id,
    reg_util_pkg.student_name(e.student_id) AS full_name,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.letter_grade(e.score) AS grade_letter,
    reg_util_pkg.seats_left(e.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    reg_util_pkg.format_rwf(c.credits * reg_constants_pkg.c_tuition_per_credit) AS course_tuition
FROM enrollments e
JOIN courses c ON c.course_id = e.course_id
FETCH FIRST 5 ROWS ONLY;
/