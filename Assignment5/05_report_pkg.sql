-- ============================================================================
-- SCRIPT  : 05_report_pkg.sql
-- PURPOSE : Phase 4 - Tuition Functions and Reporting Package (report_pkg)
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculation and academic reports (R3, R6, R7, R10)
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg;

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ===========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : calculates tuition amount for a given credit count
    -- Params  : p_credits IN NUMBER
    -- Returns : NUMBER
    -- Rules   : R10
    -- ===========================================
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ===========================================
    -- FUNCTION: tuition_for_student
    -- Purpose : sums Active enrollment credits for a student and delegates to tuition_for_credits
    -- Params  : p_student_id IN NUMBER
    -- Returns : NUMBER
    -- Rules   : R10
    -- ===========================================
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- ===========================================
    -- PROCEDURE: student_transcript
    -- Purpose  : prints course-by-course transcript, GPA, credits, and tuition
    -- Params   : p_student_id IN NUMBER
    -- Rules    : R6, R7, R10
    -- ===========================================
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        CURSOR cur_student_enr(cp_student_id NUMBER) IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status
            FROM   enrollments e
            JOIN   courses c ON c.course_id = e.course_id
            WHERE  e.student_id = cp_student_id
            ORDER BY c.course_code;

        v_gpa            students.gpa%TYPE;
        v_active_credits NUMBER := 0;
        v_grade          VARCHAR2(2);
    BEGIN
        SELECT gpa
        INTO   v_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('==============================================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id) ||
                             ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('==============================================================================');
        DBMS_OUTPUT.PUT_LINE(
            RPAD('CODE', 8) || ' | ' ||
            RPAD('COURSE NAME', 32) || ' | ' ||
            LPAD('CR', 2) || ' | ' ||
            RPAD('SCORE', 10) || ' | ' ||
            'GRADE'
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));

        FOR r_enr IN cur_student_enr(p_student_id) LOOP
            v_grade := reg_util_pkg.letter_grade(r_enr.score);

            IF r_enr.status = reg_constants_pkg.c_enrollment_active THEN
                v_active_credits := v_active_credits + r_enr.credits;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r_enr.course_code, 8) || ' | ' ||
                RPAD(r_enr.course_name, 32) || ' | ' ||
                LPAD(r_enr.credits, 2) || ' | ' ||
                RPAD(NVL(TO_CHAR(r_enr.score, 'FM990.0'), 'Not graded'), 10) || ' | ' ||
                NVL(v_grade, '-')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa, 'FM990.00'), 'N/A') ||
            ' | Active Credits: ' || v_active_credits ||
            ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
    END student_transcript;

    -- ===========================================
    -- PROCEDURE: course_report
    -- Purpose  : prints seats left and R6 grade distribution per course using nested cursors
    -- Params   : p_department IN VARCHAR2 DEFAULT NULL
    -- Rules    : R3, R6
    -- ===========================================
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR cur_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department
            FROM   courses
            WHERE  p_department IS NULL
            OR     UPPER(department) = UPPER(TRIM(p_department))
            ORDER BY department, course_code;

        CURSOR cur_enrollments(cp_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        v_course   cur_courses%ROWTYPE;
        v_grade    VARCHAR2(2);
        v_a        PLS_INTEGER;
        v_b        PLS_INTEGER;
        v_c        PLS_INTEGER;
        v_d        PLS_INTEGER;
        v_f        PLS_INTEGER;
        v_ungraded PLS_INTEGER;
        v_found    BOOLEAN := FALSE;
    BEGIN
        OPEN cur_courses;
        LOOP
            FETCH cur_courses INTO v_course;
            EXIT WHEN cur_courses%NOTFOUND;

            v_found := TRUE;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

            FOR r_enr IN cur_enrollments(v_course.course_id) LOOP
                v_grade := reg_util_pkg.letter_grade(r_enr.score);

                IF v_grade IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_a THEN
                    v_a := v_a + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_b THEN
                    v_b := v_b + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_c THEN
                    v_c := v_c + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_d THEN
                    v_d := v_d + 1;
                ELSE
                    v_f := v_f + 1;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course.course_code, 8) || ' | ' ||
                RPAD(v_course.course_name, 30) || ' | Seats left: ' ||
                LPAD(reg_util_pkg.seats_left(v_course.course_id), 2) ||
                ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
                ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ungraded
            );
        END LOOP;
        CLOSE cur_courses;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || NVL(p_department, 'ALL'));
        END IF;
    END course_report;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg;

-- ----------------------------------------------------------------------------
-- Verification Queries and Blocks
-- ----------------------------------------------------------------------------

-- 4.1 Tuition via report_pkg for students 1001 to 1010 (compare with Phase 0 baseline)
COLUMN student_name      FORMAT A20
COLUMN formatted_tuition FORMAT A18

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                       AS student_name,
       report_pkg.tuition_for_student(s.student_id)                  AS tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- 4.2 Student transcript for student 1001
BEGIN
    report_pkg.student_transcript(1001);
END;
/

-- 4.3 Course report for Computer Science (compare with Phase 0 grade distribution)
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Course Report: Computer Science ===');
    report_pkg.course_report('Computer Science');
END;
/

-- 4.3 Course report for all departments
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Course Report: All Departments ===');
    report_pkg.course_report;
END;
/
