CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a THEN
            RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b THEN
            RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c THEN
            RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;


    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_round_step
        ) * reg_constants_pkg.c_round_step;
    END round_score;


    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_name VARCHAR2(200);
    BEGIN
        SELECT TRIM(first_name || ' ' || last_name)
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_name;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name) || ' ' || TRIM(p_last_name)
        );
    END student_name;

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_max       NUMBER;
        v_enrolled  NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_active_status;

        RETURN v_max - v_enrolled;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(p_course_code);

        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'RWF ' ||
               TO_CHAR(
                   p_amount,
                   'FM999G999G999G999G990'
               );
    END format_rwf;

END reg_util_pkg;
/

SELECT
    student_id,
    reg_util_pkg.student_name(student_id) AS student_name,
    reg_util_pkg.letter_grade(average_score) AS sample_grade,
    reg_util_pkg.round_score(average_score) AS rounded_score
FROM (
    SELECT student_id, AVG(score) AS average_score
    FROM enrollments
    WHERE score IS NOT NULL
    GROUP BY student_id
)
WHERE ROWNUM <= 5;

SELECT
    course_id,
    course_code,
    reg_util_pkg.seats_left(course_id) AS seats_by_id,
    reg_util_pkg.seats_left(course_code) AS seats_by_code
FROM courses
WHERE ROWNUM <= 5;

SELECT
    reg_util_pkg.student_name('djamaladine', 'salim') AS supplied_name,
    reg_util_pkg.format_rwf(1500000) AS formatted_amount
FROM dual;

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_UTIL_PKG'
ORDER BY OBJECT_TYPE;

SELECT *
FROM USER_ERRORS
WHERE NAME = 'REG_UTIL_PKG';
