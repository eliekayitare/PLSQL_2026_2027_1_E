
-- ============================================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculations and academic reports.
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report.
-- Author  : [SHEMA CEDRIC] ID  : [29545]
-- ============================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;


    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;


    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
 -- ========================================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : Calculates tuition for a given number of credits.
    -- Parameter:
    --   p_credits - total number of credits.
    -- Returns  : Tuition amount in RWF.
    -- Rule     : R10.
    -- ========================================================

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits <= 0 THEN
            RETURN 0;
        END IF;
        RETURN p_credits * reg_constants_pkg.c_tuition_per_cr;
    END tuition_for_credits;

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) IS
        v_student_name  VARCHAR2(200);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER := 0;
        v_grade_disp    VARCHAR2(10);
        v_score_disp    VARCHAR2(20);
    BEGIN
        SELECT reg_util_pkg.student_name(student_id), gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('====================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || v_student_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('====================================================');

        FOR rec IN (
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.status,
                e.score
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            IF rec.score IS NULL THEN
                v_score_disp := 'Not graded';
                v_grade_disp := '-';
            ELSE
                v_score_disp := TO_CHAR(rec.score, 'FM990.0');
                v_grade_disp := reg_util_pkg.letter_grade(rec.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                rec.course_code || ' | ' ||
                rec.course_name || ' | Credits: ' || rec.credits ||
                ' | Score: ' || v_score_disp ||
                ' | Grade: ' || v_grade_disp
            );

            IF rec.status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + NVL(rec.credits, 0);
            END IF;
        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA          : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition      : ' || reg_util_pkg.format_rwf(v_tuition));
        DBMS_OUTPUT.PUT_LINE('====================================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
    END student_transcript;

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    ) IS
        CURSOR c_courses IS
            SELECT
                c.course_id,
                c.course_code,
                c.course_name,
                c.department AS department_name
            FROM courses c
            WHERE p_department IS NULL
               OR UPPER(TRIM(c.department)) = UPPER(TRIM(p_department))
            ORDER BY c.course_code;

        CURSOR c_enrollments(cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id;

        v_course_rec c_courses%ROWTYPE;
        v_grade      VARCHAR2(5);
        v_cnt_a      NUMBER;
        v_cnt_b      NUMBER;
        v_cnt_c      NUMBER;
        v_cnt_d      NUMBER;
        v_cnt_f      NUMBER;
        v_cnt_ungrad NUMBER;
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course_rec;
            EXIT WHEN c_courses%NOTFOUND;

            v_cnt_a      := 0;
            v_cnt_b      := 0;
            v_cnt_c      := 0;
            v_cnt_d      := 0;
            v_cnt_f      := 0;
            v_cnt_ungrad := 0;

            FOR e_rec IN c_enrollments(v_course_rec.course_id) LOOP
                IF e_rec.score IS NULL THEN
                    v_cnt_ungrad := v_cnt_ungrad + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(e_rec.score);
                    CASE v_grade
                        WHEN 'A' THEN v_cnt_a := v_cnt_a + 1;
                        WHEN 'B' THEN v_cnt_b := v_cnt_b + 1;
                        WHEN 'C' THEN v_cnt_c := v_cnt_c + 1;
                        WHEN 'D' THEN v_cnt_d := v_cnt_d + 1;
                        ELSE v_cnt_f := v_cnt_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                v_course_rec.course_code || ' (' || v_course_rec.department_name || ')' ||
                ' | Seats left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course_rec.course_id)), 'N/A') ||
                ' | A=' || v_cnt_a ||
                ', B=' || v_cnt_b ||
                ', C=' || v_cnt_c ||
                ', D=' || v_cnt_d ||
                ', F=' || v_cnt_f ||
                ', Ungraded=' || v_cnt_ungrad
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg;

SHOW ERRORS PACKAGE BODY report_pkg;


-- ============================================================
-- TEST 1: TUITION BASELINE COMPARISON
-- Compare package tuition with original SQL calculation.
-- Students 1001 to 1010.
-- ============================================================

SELECT
    s.student_id,

    s.first_name || ' ' || s.last_name AS full_name,

    NVL(SUM(c.credits), 0) AS total_credits,

    NVL(SUM(c.credits), 0) * 150000 AS baseline_tuition,

    report_pkg.tuition_for_student(s.student_id)
        AS package_tuition,

    report_pkg.tuition_for_student(s.student_id)
        - (NVL(SUM(c.credits), 0) * 150000)
        AS difference

FROM STUDENTS s

LEFT JOIN ENROLLMENTS e
    ON s.student_id = e.student_id
    AND e.status = 'Active'

LEFT JOIN COURSES c
    ON e.course_id = c.course_id

WHERE s.student_id BETWEEN 1001 AND 1010

GROUP BY
    s.student_id,
    s.first_name,
    s.last_name

ORDER BY s.student_id;


-- ============================================================
-- TEST 2: TUITION FOR CREDITS
-- ============================================================

SELECT
    10 AS credits,
    report_pkg.tuition_for_credits(10) AS tuition_rwf
FROM DUAL;


-- ============================================================
-- TEST 3: STUDENT TRANSCRIPT
-- ============================================================

BEGIN

    report_pkg.student_transcript(1001);

END;
/

-- ============================================================
-- TEST 4: COMPUTER SCIENCE COURSE REPORT
-- ============================================================

BEGIN

    report_pkg.course_report('Computer Science');

END;
/

-- ============================================================
-- TEST 5: ALL DEPARTMENTS
-- ============================================================

BEGIN

    report_pkg.course_report;

END;
/
-- ============================================================
-- END OF PHASE 4
-- ============================================================