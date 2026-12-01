-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript and course report
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 250
SET PAGESIZE 100

CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/
SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- -------------------------------------------
    -- tuition_for_credits
    -- Purpose : tuition for a number of credits
    -- Params  : p_credits IN (NULL counts as 0)
    -- Rules   : R10 (rate from reg_constants_pkg)
    -- -------------------------------------------
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -------------------------------------------
    -- tuition_for_student
    -- Purpose : tuition of one student over his Active enrollments
    -- Params  : p_student_id IN
    -- Returns : the amount (0 with no enrollments, NULL if no such student)
    -- Rules   : R10 ; calls tuition_for_credits
    -- -------------------------------------------
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_exists  PLS_INTEGER;
        v_credits NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO   v_exists
        FROM   students
        WHERE  student_id = p_student_id;

        IF v_exists = 0 THEN
            RETURN NULL;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- -------------------------------------------
    -- student_transcript
    -- Purpose : print one line per course, then GPA, credits, tuition
    -- Params  : p_student_id IN
    -- Rules   : R6 (grade), R10 (tuition) ; cursor FOR loop
    -- -------------------------------------------
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        CURSOR c_courses (cp_student_id NUMBER) IS
            SELECT c.course_code, c.course_name, c.credits, e.score, e.status
            FROM   enrollments e
            JOIN   courses c ON c.course_id = e.course_id
            WHERE  e.student_id = cp_student_id
            ORDER BY c.course_code;

        v_gpa            students.gpa%TYPE;
        v_total_credits  NUMBER := 0;
        v_lines          PLS_INTEGER := 0;
        v_score_text     VARCHAR2(20);
    BEGIN
        BEGIN
            SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== Transcript: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32) || LPAD('Credits', 8)
                             || LPAD('Score', 12) || LPAD('Grade', 7));

        FOR r IN c_courses(p_student_id) LOOP
            v_lines := v_lines + 1;

            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_total_credits := v_total_credits + NVL(r.credits, 0);
            END IF;

            IF r.score IS NULL THEN
                v_score_text := 'Not graded';
            ELSE
                v_score_text := TO_CHAR(r.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                                 || RPAD(SUBSTR(r.course_name, 1, 31), 32)
                                 || LPAD(TO_CHAR(r.credits), 8)
                                 || LPAD(v_score_text, 12)
                                 || LPAD(NVL(reg_util_pkg.letter_grade(r.score), '-'), 7));
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('GPA            : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'Not set'));
        DBMS_OUTPUT.PUT_LINE('Total credits  : ' || v_total_credits || ' (Active enrollments)');
        DBMS_OUTPUT.PUT_LINE('Tuition        : '
                             || reg_util_pkg.format_rwf(tuition_for_credits(v_total_credits)));
    END student_transcript;

    -- -------------------------------------------
    -- course_report
    -- Purpose : for each course of a department, print seats left and
    --           the grade distribution
    -- Params  : p_department IN (NULL = all departments)
    -- Rules   : R3 (seats_left), R6 (letter_grade) ;
    --           explicit outer cursor + inner cursor with a parameter
    -- -------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_course_list IS
            SELECT course_id, course_code, course_name, department, max_students
            FROM   courses
            WHERE  p_department IS NULL
            OR     UPPER(department) = UPPER(TRIM(p_department))
            ORDER BY department, course_code;

        CURSOR c_scores (cp_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        r_course    c_course_list%ROWTYPE;
        v_a         PLS_INTEGER;
        v_b         PLS_INTEGER;
        v_c         PLS_INTEGER;
        v_d         PLS_INTEGER;
        v_f         PLS_INTEGER;
        v_ungraded  PLS_INTEGER;
        v_courses   PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Course report: ' || NVL(p_department, 'All departments') || ' =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30) || LPAD('Max', 5)
                             || LPAD('Left', 6) || LPAD('A', 4) || LPAD('B', 4) || LPAD('C', 4)
                             || LPAD('D', 4) || LPAD('F', 4) || LPAD('Ungraded', 10));

        OPEN c_course_list;
        LOOP
            FETCH c_course_list INTO r_course;
            EXIT WHEN c_course_list%NOTFOUND;

            v_courses  := v_courses + 1;
            v_a        := 0;
            v_b        := 0;
            v_c        := 0;
            v_d        := 0;
            v_f        := 0;
            v_ungraded := 0;

            FOR r_score IN c_scores(r_course.course_id) LOOP
                CASE reg_util_pkg.letter_grade(r_score.score)
                    WHEN reg_constants_pkg.c_letter_a THEN v_a := v_a + 1;
                    WHEN reg_constants_pkg.c_letter_b THEN v_b := v_b + 1;
                    WHEN reg_constants_pkg.c_letter_c THEN v_c := v_c + 1;
                    WHEN reg_constants_pkg.c_letter_d THEN v_d := v_d + 1;
                    WHEN reg_constants_pkg.c_letter_f THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 9)
                                 || RPAD(SUBSTR(r_course.course_name, 1, 29), 30)
                                 || LPAD(TO_CHAR(r_course.max_students), 5)
                                 || LPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(r_course.course_id)), '-'), 6)
                                 || LPAD(v_a, 4) || LPAD(v_b, 4) || LPAD(v_c, 4)
                                 || LPAD(v_d, 4) || LPAD(v_f, 4) || LPAD(v_ungraded, 10));
        END LOOP;
        CLOSE c_course_list;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_course_list%ISOPEN THEN
                CLOSE c_course_list;
            END IF;
            RAISE;
    END course_report;

END report_pkg;
/
SHOW ERRORS PACKAGE BODY report_pkg

COLUMN full_name     FORMAT A20
COLUMN package_text  FORMAT A16
COLUMN check_result  FORMAT A10

PROMPT ===== 4.1 Tuition from report_pkg compared with the Phase 0 baseline =====

SELECT b.student_id,
       b.full_name,
       b.total_credits,
       b.baseline_tuition,
       report_pkg.tuition_for_student(b.student_id)                          AS package_tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(b.student_id)) AS package_text,
       CASE WHEN b.baseline_tuition = report_pkg.tuition_for_student(b.student_id)
            THEN 'MATCH' ELSE 'DIFFERENT' END                                AS check_result
FROM  (SELECT s.student_id,
              s.first_name || ' ' || s.last_name AS full_name,
              NVL(SUM(c.credits), 0)             AS total_credits,
              NVL(SUM(c.credits), 0) * 150000    AS baseline_tuition
       FROM   students s
       LEFT JOIN enrollments e ON e.student_id = s.student_id AND e.status = 'Active'
       LEFT JOIN courses c     ON c.course_id  = e.course_id
       WHERE  s.student_id BETWEEN 1001 AND 1010
       GROUP BY s.student_id, s.first_name, s.last_name) b
ORDER BY b.student_id;

PROMPT ===== 4.2 Student transcript (student 1001) =====

BEGIN
    report_pkg.student_transcript(1001);
END;
/

PROMPT ===== 4.3 Course report for Computer Science (compare with Phase 0 query) =====

BEGIN
    report_pkg.course_report('Computer Science');
END;
/

PROMPT ===== 4.3 Course report for all departments =====

BEGIN
    report_pkg.course_report;
END;
/