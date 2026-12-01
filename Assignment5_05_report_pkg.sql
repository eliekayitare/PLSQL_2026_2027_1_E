-- ============================================================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculation functions (SQL-callable) and formatted
--           student transcript and course grade distribution reports
--           (Rules R6, R7, R10).
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : [Charles IRADUKUNDA] | ID: [20252SEN115]
-- ============================================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate total tuition in RWF for a student's Active enrollments (Rule R10)
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    -- Multiply credit count by the official tuition rate constant (Rule R10)
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    -- Print a formatted academic transcript and tuition summary for a student
    PROCEDURE student_transcript(p_student_id IN NUMBER);

    -- Print seats left and grade distribution by department (or all departments)
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ========================================================================
    -- Function : tuition_for_credits
    -- Purpose  : Applies the tuition-per-credit constant to a credit count.
    -- Params   : p_credits IN NUMBER
    -- Rules    : R10 (pure function, callable from SQL)
    -- ========================================================================
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ========================================================================
    -- Function : tuition_for_student
    -- Purpose  : Calculates total tuition across a student's Active enrollments
    --            by delegating rate multiplication to tuition_for_credits.
    -- Params   : p_student_id IN NUMBER
    -- Rules    : R10 (pure function, callable from SQL)
    -- ========================================================================
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON e.course_id = c.course_id
         WHERE e.student_id = p_student_id
           AND e.status     = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- ========================================================================
    -- Procedure : student_transcript
    -- Purpose   : Uses a cursor FOR loop to print a student's enrolled courses,
    --             scores/grades, GPA, total active credits, and tuition.
    -- Params    : p_student_id IN NUMBER
    -- Rules     : R6, R7, R10
    -- ========================================================================
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_student_gpa   students.gpa%TYPE;
        v_student_name  VARCHAR2(150);
        v_total_credits NUMBER := 0;
        v_course_count  NUMBER := 0;
        v_score_text    VARCHAR2(20);
        v_grade_text    VARCHAR2(5);

        CURSOR c_transcript IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.status,
                   e.score
              FROM enrollments e
              JOIN courses c
                ON e.course_id = c.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;
    BEGIN
        -- Verify student exists and fetch current GPA
        BEGIN
            SELECT gpa
              INTO v_student_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
                RETURN;
        END;

        v_student_name := reg_util_pkg.student_name(p_student_id);

        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT : ' || v_student_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            RPAD('CODE', 10) ||
            RPAD('COURSE NAME', 32) ||
            RPAD('CREDITS', 9) ||
            RPAD('SCORE', 12) ||
            'GRADE'
        );
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

        FOR rec IN c_transcript LOOP
            v_course_count := v_course_count + 1;

            IF rec.status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + NVL(rec.credits, 0);
            END IF;

            IF rec.score IS NULL THEN
                v_score_text := 'Not graded';
                v_grade_text := '-';
            ELSE
                v_score_text := TO_CHAR(rec.score, 'FM990.0');
                v_grade_text := reg_util_pkg.letter_grade(rec.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 10) ||
                RPAD(SUBSTR(rec.course_name, 1, 30), 32) ||
                RPAD(TO_CHAR(rec.credits), 9) ||
                RPAD(v_score_text, 12) ||
                v_grade_text
            );
        END LOOP;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments recorded.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_student_gpa, 'FM0.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Total Tuition : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END student_transcript;

    -- ========================================================================
    -- Procedure : course_report
    -- Purpose   : Uses an explicit outer cursor over courses (by department or
    --             all) and a parameterized inner cursor over enrollments to
    --             print seats left and grade distribution (A-F + Ungraded).
    -- Params    : p_department IN VARCHAR2 DEFAULT NULL
    -- Rules     : R3, R6
    -- ========================================================================
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        -- Explicit outer cursor over courses
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department,
                   max_students
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(TRIM(department)) = UPPER(TRIM(p_department))
             ORDER BY department, course_code;

        -- Parameterized inner cursor over enrollments for a given course
        CURSOR c_enrollments(cp_course_id NUMBER) IS
            SELECT enrollment_id,
                   score,
                   status
              FROM enrollments
             WHERE course_id = cp_course_id;

        v_course      c_courses%ROWTYPE;
        v_grade       VARCHAR2(2);
        v_cnt_a       NUMBER;
        v_cnt_b       NUMBER;
        v_cnt_c       NUMBER;
        v_cnt_d       NUMBER;
        v_cnt_f       NUMBER;
        v_cnt_ungraded NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('==============================================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - DEPARTMENT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            RPAD('CODE', 9) ||
            RPAD('COURSE NAME', 28) ||
            RPAD('SEATS', 7) ||
            RPAD('A', 4) ||
            RPAD('B', 4) ||
            RPAD('C', 4) ||
            RPAD('D', 4) ||
            RPAD('F', 4) ||
            'UNGRADED'
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------------');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_cnt_a        := 0;
            v_cnt_b        := 0;
            v_cnt_c        := 0;
            v_cnt_d        := 0;
            v_cnt_f        := 0;
            v_cnt_ungraded := 0;

            FOR enr IN c_enrollments(v_course.course_id) LOOP
                IF enr.score IS NULL THEN
                    v_cnt_ungraded := v_cnt_ungraded + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(enr.score);

                    IF v_grade = reg_constants_pkg.c_grade_a THEN
                        v_cnt_a := v_cnt_a + 1;
                    ELSIF v_grade = reg_constants_pkg.c_grade_b THEN
                        v_cnt_b := v_cnt_b + 1;
                    ELSIF v_grade = reg_constants_pkg.c_grade_c THEN
                        v_cnt_c := v_cnt_c + 1;
                    ELSIF v_grade = reg_constants_pkg.c_grade_d THEN
                        v_cnt_d := v_cnt_d + 1;
                    ELSE
                        v_cnt_f := v_cnt_f + 1;
                    END IF;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course.course_code, 9) ||RPAD(SUBSTR(v_course.course_name, 1, 26), 28) ||
RPAD(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 7) ||
RPAD(TO_CHAR(v_cnt_a), 4) ||
RPAD(TO_CHAR(v_cnt_b), 4) ||
RPAD(TO_CHAR(v_cnt_c), 4) ||
RPAD(TO_CHAR(v_cnt_d), 4) ||
RPAD(TO_CHAR(v_cnt_f), 4) ||
v_cnt_ungraded
);
END LOOP;
CLOSE c_courses;
DBMS_OUTPUT.PUT_LINE('==============================================================================');
END course_report;
END report_pkg;
/
SHOW ERRORS PACKAGE report_pkg;
SHOW ERRORS PACKAGE BODY report_pkg;
-- Verification Calls: Compare against Phase 0 Baselines 1 & 2
PROMPT === VERIFYING REPORT_PKG TUITION AGAINST PHASE 0 BASELINE 1 ===
SELECT s.student_id,
reg_util_pkg.student_name(s.student_id)                         AS full_name,
report_pkg.tuition_for_student(s.student_id)                    AS tuition_numeric,
reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS tuition_formatted
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;
PROMPT === VERIFYING REPORT_PKG STUDENT TRANSCRIPT & COURSE REPORT ===
BEGIN
report_pkg.student_transcript(1001);
report_pkg.course_report('Computer Science');
END;
/
