-- ===========================================
-- PACKAGE : report_pkg (Phase 4.1 Tuition Functions)
-- Purpose : Tuition calculation and academic reporting (R10)
-- Public  : tuition_for_credits, tuition_for_student
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    -- -------------------------------------------
    -- Routine : tuition_for_credits
    -- Purpose : Applies centralized tuition rate constant to credit count
    -- Params  : p_credits (IN NUMBER)
    -- Rules   : R10, reg_constants_pkg.c_tuition_per_credit
    -- -------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -------------------------------------------
    -- Routine : tuition_for_student
    -- Purpose : Sums credits for Active enrollments and calls tuition_for_credits
    -- Params  : p_student_id (IN NUMBER)
    -- Rules   : R10, reg_constants_pkg.c_status_active
    -- -------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS
        v_exists        NUMBER := 0;
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
          INTO v_exists
          FROM students
         WHERE student_id = p_student_id;

        IF v_exists = 0 THEN
            RETURN NULL;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND e.status     = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;
END report_pkg;
/

-- ===========================================
-- QUERY   : Phase 4.1 Tuition Comparison (Students 1001 to 1010)
-- Purpose : Compares report_pkg.tuition_for_student against Phase 0 baseline
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS student_name,
    report_pkg.tuition_for_student(s.student_id) AS pkg_tuition_rwf,
    reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition,
    NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) * 150000 AS baseline_tuition_rwf,
    report_pkg.tuition_for_student(s.student_id)
        - (NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) * 150000) AS diff_rwf
FROM students s
LEFT JOIN enrollments e
    ON e.student_id = s.student_id
LEFT JOIN courses c
    ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id
ORDER BY s.student_id;


-- ===========================================
-- PACKAGE : report_pkg (Phase 4.2 student_transcript)
-- Purpose : Tuition calculation and academic reporting (R9, R10)
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript (course_report follows next)
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    -- -------------------------------------------
    -- Routine : tuition_for_credits
    -- Purpose : Applies centralized tuition rate constant to credit count
    -- Params  : p_credits (IN NUMBER)
    -- Rules   : R10, reg_constants_pkg.c_tuition_per_credit
    -- -------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -------------------------------------------
    -- Routine : tuition_for_student
    -- Purpose : Sums credits for Active enrollments and calls tuition_for_credits
    -- Params  : p_student_id (IN NUMBER)
    -- Rules   : R10, reg_constants_pkg.c_status_active
    -- -------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS
        v_exists        NUMBER := 0;
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
          INTO v_exists
          FROM students
         WHERE student_id = p_student_id;

        IF v_exists = 0 THEN
            RETURN NULL;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND e.status     = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- -------------------------------------------
    -- Routine : student_transcript
    -- Purpose : Prints per-course enrollment lines plus GPA, total credits,
    --           and formatted tuition for a student
    -- Params  : p_student_id (IN NUMBER)
    -- Rules   : R9, R10, reg_constants_pkg.c_status_active
    -- -------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) IS
        v_student_name  VARCHAR2(200);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_course_cnt    NUMBER := 0;
        v_score_str     VARCHAR2(30);
        v_grade_str     VARCHAR2(10);
        v_tuition_amt   NUMBER;
    BEGIN
        BEGIN
            SELECT reg_util_pkg.student_name(student_id), NVL(gpa, 0)
              INTO v_student_name, v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ID ' || NVL(TO_CHAR(p_student_id), 'NULL') || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('=== Transcript: ' || v_student_name || ' (ID: ' || p_student_id || ') ===');

        FOR r_enr IN (
            SELECT
                c.course_code,
                c.course_name,
                NVL(c.credits, 0) AS credits,
                e.score,
                e.status
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code, e.enrollment_id
        ) LOOP
            v_course_cnt := v_course_cnt + 1;

            IF r_enr.score IS NULL THEN
                v_score_str := 'Not graded';
                v_grade_str := '-';
            ELSE
                v_score_str := TO_CHAR(ROUND(r_enr.score, 1), 'FM990.0');
                v_grade_str := reg_util_pkg.letter_grade(ROUND(r_enr.score, 1));
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                r_enr.course_code || ' | ' ||
                r_enr.course_name || ' | ' ||
                r_enr.credits || ' cr | ' ||
                v_score_str || ' | ' ||
                v_grade_str
            );

            IF r_enr.status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + r_enr.credits;
            END IF;
        END LOOP;

        IF v_course_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found.');
        END IF;

        v_tuition_amt := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE('GPA           : ' || TO_CHAR(v_gpa, 'FM0.00'));
        DBMS_OUTPUT.PUT_LINE('Total Credits : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : ' || reg_util_pkg.format_rwf(v_tuition_amt));
    END student_transcript;
END report_pkg;
/


