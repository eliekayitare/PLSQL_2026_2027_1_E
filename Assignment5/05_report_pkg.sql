-- =====================================================================
-- FILE   : 05_report_pkg.sql
-- PHASE  : 4 - report_pkg (15 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Tuition functions + transcript and course reports with cursors.
-- Uses reg_util_pkg for every helper call; no fixed values here.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ----------------------------------------------------------------
-- SPECIFICATION
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE report_pkg AS
    -- ==========================================================
    -- PACKAGE : report_pkg
    -- Purpose : Tuition (R10), transcript and course reports
    -- Public  : tuition_for_student, tuition_for_credits,
    --           student_transcript, course_report
    -- Author  : Hornella Murerwa | ID: 28229
    -- ==========================================================

    FUNCTION tuition_for_credits (p_credits    IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript (p_student_id IN NUMBER);
    PROCEDURE course_report      (p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/
SHOW ERRORS

-- ----------------------------------------------------------------
-- BODY
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    ------------------------------------------------------------
    -- tuition_for_credits - rate * credits
    ------------------------------------------------------------
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits,0) * reg_constants_pkg.c_tuition_rate;
    END tuition_for_credits;

    ------------------------------------------------------------
    -- tuition_for_student (R10) - sums Active enrollment credits
    ------------------------------------------------------------
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses     c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrol_active;

        RETURN tuition_for_credits(v_credits);   -- delegate
    END tuition_for_student;

    ------------------------------------------------------------
    -- student_transcript - cursor FOR loop
    ------------------------------------------------------------
    PROCEDURE student_transcript (p_student_id IN NUMBER) IS
        v_name     VARCHAR2(100);
        v_gpa      students.gpa%TYPE;
        v_credits  NUMBER := 0;
    BEGIN
        v_name := reg_util_pkg.student_name(p_student_id);

        BEGIN
            SELECT NVL(gpa,0) INTO v_gpa
            FROM   students WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== Transcript : ' || v_name
                             || ' (ID ' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE',8) || RPAD('COURSE NAME',30)
                             || RPAD('CR',4) || RPAD('SCORE',8) || 'GR');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));

        FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                         e.score, e.status
                  FROM   enrollments e
                  JOIN   courses     c ON c.course_id = e.course_id
                  WHERE  e.student_id = p_student_id
                  ORDER  BY c.course_code) LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 8) ||
                RPAD(SUBSTR(r.course_name,1,28), 30) ||
                RPAD(r.credits, 4) ||
                RPAD(NVL(TO_CHAR(r.score),'Not graded'), 8) ||
                NVL(reg_util_pkg.letter_grade(r.score),'-'));

            IF r.status = reg_constants_pkg.c_enrol_active THEN
                v_credits := v_credits + r.credits;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));
        DBMS_OUTPUT.PUT_LINE('GPA           : ' || v_gpa);
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
            || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    END student_transcript;

    ------------------------------------------------------------
    -- course_report - EXPLICIT outer cursor + parameterised inner
    -- Filters on COURSES.DEPARTMENT directly; NULL means all departments.
    ------------------------------------------------------------
    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses (cp_dept VARCHAR2) IS
            SELECT course_id, course_code, course_name,
                   credits, max_students, department
            FROM   courses
            WHERE  cp_dept IS NULL
               OR  department = cp_dept
            ORDER  BY department, course_code;

        -- Inner parameterised cursor over enrollments of ONE course
        CURSOR c_enr (cp_course_id NUMBER) IS
            SELECT score FROM enrollments WHERE course_id = cp_course_id;

        r_c       c_courses%ROWTYPE;
        r_e       c_enr%ROWTYPE;
        v_a NUMBER; v_b NUMBER; v_cg NUMBER; v_d NUMBER; v_f NUMBER; v_u NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Course Report '
            || CASE WHEN p_department IS NULL THEN '(ALL departments)'
                    ELSE '(' || p_department || ')' END || ' =====');

        OPEN c_courses(p_department);
        LOOP
            FETCH c_courses INTO r_c;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0; v_b := 0; v_cg := 0; v_d := 0; v_f := 0; v_u := 0;

            OPEN c_enr(r_c.course_id);
            LOOP
                FETCH c_enr INTO r_e;
                EXIT WHEN c_enr%NOTFOUND;

                CASE reg_util_pkg.letter_grade(r_e.score)
                    WHEN 'A' THEN v_a  := v_a  + 1;
                    WHEN 'B' THEN v_b  := v_b  + 1;
                    WHEN 'C' THEN v_cg := v_cg + 1;
                    WHEN 'D' THEN v_d  := v_d  + 1;
                    WHEN 'F' THEN v_f  := v_f  + 1;
                    ELSE          v_u  := v_u  + 1;
                END CASE;
            END LOOP;
            CLOSE c_enr;

            DBMS_OUTPUT.PUT_LINE(
                r_c.course_code || ' ' || RPAD(SUBSTR(r_c.course_name,1,24),26)
                || ' seats_left=' || reg_util_pkg.seats_left(r_c.course_id)
                || '  A=' || v_a  || ' B=' || v_b  || ' C=' || v_cg
                || ' D=' || v_d  || ' F=' || v_f  || ' U=' || v_u);
        END LOOP;
        CLOSE c_courses;
    END course_report;

END report_pkg;
/
SHOW ERRORS

PROMPT ==========================================================
PROMPT  Compare tuition_for_student with the Phase 0 baseline
PROMPT ==========================================================

COLUMN student_id FORMAT 9999
COLUMN full_name  FORMAT A28
COLUMN tuition_rwf FORMAT A20

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS full_name,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id))
         AS tuition_rwf
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;
