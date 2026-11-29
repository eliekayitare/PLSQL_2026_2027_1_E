
-- Task to do: reg_util_pkg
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

FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        CASE
            WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN
                RETURN 'A';
            WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN
                RETURN 'B';
            WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN
                RETURN 'C';
            WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN
                RETURN 'D';
            ELSE
                RETURN 'F';
        END CASE;
    END letter_grade;
-- Purpose : Round a score to the nearest c_round_step (0.5).
   
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_round_step)
               * reg_constants_pkg.c_round_step;
    END round_score;

    -- Purpose : Return formatted student full name by ID, or 'Unknown student'.

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        SELECT first_name, last_name
          INTO v_first, v_last
          FROM students
         WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- Purpose : Format a first and last name trimmed in proper case.
   
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        v_full VARCHAR2(200);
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

    -- Purpose : Return available seats (max_students minus Active enrollments)
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students NUMBER;
        v_active_cnt   NUMBER;
    BEGIN
        IF p_course_id IS NULL THEN
            RETURN NULL;
        END IF;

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

    -- Purpose : Return available seats for a course by course_code, delegating

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT course_id
          INTO v_course_id
          FROM courses
         WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Purpose : Format a numeric amount as 'RWF 1,500,000'.
  
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN 'RWF 0';
        END IF;

        RETURN 'RWF ' || TRIM(TO_CHAR(ROUND(p_amount), '999,999,999,999'));
    END format_rwf;
END reg_util_pkg;
/

-- Proof that every public function works inside a SELECT statement
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
       c.course_code,
       reg_util_pkg.round_score(e.score) AS rounded_score,
       reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS calc_grade,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000) AS course_tuition
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses c  ON c.course_id = e.course_id
 WHERE ROWNUM <= 5;