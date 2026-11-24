CREATE OR REPLACE PACKAGE reg_util_pkg AS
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

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS
    -- Purpose: Return letter grade (R6) for a score, or NULL if score is NULL
    -- Parameters: p_score (IN NUMBER)
    -- Rules: R6 (via reg_constants_pkg bounds)
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
        v_score NUMBER;
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        v_score := round_score(p_score);

        IF v_score >= reg_constants_pkg.c_grade_a_min THEN
            RETURN 'A';
        ELSIF v_score >= reg_constants_pkg.c_grade_b_min THEN
            RETURN 'B';
        ELSIF v_score >= reg_constants_pkg.c_grade_c_min THEN
            RETURN 'C';
        ELSIF v_score >= reg_constants_pkg.c_grade_d_min THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;

    -- Purpose: Round a score to the nearest 0.5 step (R5)
    -- Parameters: p_score (IN NUMBER)
    -- Rules: R5 (via reg_constants_pkg.c_score_round_step)
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
        v_step NUMBER := reg_constants_pkg.c_score_round_step;
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / v_step) * v_step;
    END round_score;

    -- Purpose: Return student full name by student_id, or 'Unknown student'
    -- Parameters: p_student_id (IN NUMBER)
    -- Rules: Lookup helper
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        SELECT first_name, last_name
        INTO   v_first_name, v_last_name
        FROM   students
        WHERE  student_id = p_student_id;

        RETURN student_name(v_first_name, v_last_name);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- Purpose: Format trimmed first and last names in proper case
    -- Parameters: p_first_name (IN VARCHAR2), p_last_name (IN VARCHAR2)
    -- Rules: Formatting helper
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        v_full VARCHAR2(400);
    BEGIN
        v_full := TRIM(
            INITCAP(TRIM(NVL(p_first_name, ''))) || ' ' ||
            INITCAP(TRIM(NVL(p_last_name, '')))
        );

        IF v_full IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        RETURN v_full;
    END student_name;

    -- Purpose: Calculate remaining seats by course_id (max_students - Active enrollments)
    -- Parameters: p_course_id (IN NUMBER)
    -- Rules: R3 (via reg_constants_pkg.c_status_active)
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students courses.max_students%TYPE;
        v_active_cnt   NUMBER := 0;
    BEGIN
        IF p_course_id IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT max_students
        INTO   v_max_students
        FROM   courses
        WHERE  course_id = p_course_id;

        SELECT COUNT(*)
        INTO   v_active_cnt
        FROM   enrollments
        WHERE  course_id = p_course_id
          AND  status = reg_constants_pkg.c_status_active;

        RETURN v_max_students - v_active_cnt;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Purpose: Calculate remaining seats by course_code by delegating to seats_left(NUMBER)
    -- Parameters: p_course_code (IN VARCHAR2)
    -- Rules: R3 (delegates to seats_left(p_course_id))
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  course_code = p_course_code;

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Purpose: Format numeric amount as RWF currency string
    -- Parameters: p_amount (IN NUMBER)
    -- Rules: R10 formatting helper
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' || TO_CHAR(ROUND(p_amount), 'FM999,999,999,999');
    END format_rwf;
END reg_util_pkg;
/

-- Proof query: call all public functions on real rows inside a single SELECT
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER  BY object_type, object_name;

SHOW ERRORS PACKAGE REG_UTIL_PKG;
SHOW ERRORS PACKAGE BODY REG_UTIL_PKG;

SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id) AS student_by_id,
       reg_util_pkg.student_name('  gisele ', ' ihimbazwe ') AS formatted_name,
       e.score AS raw_score,
       reg_util_pkg.round_score(e.score) AS rounded_score,
       reg_util_pkg.letter_grade(e.score) AS grade,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
       reg_util_pkg.format_rwf(NVL(c.credits, 0) * 150000) AS course_tuition
FROM   enrollments e
JOIN   courses c
       ON c.course_id = e.course_id
WHERE  ROWNUM <= 5;