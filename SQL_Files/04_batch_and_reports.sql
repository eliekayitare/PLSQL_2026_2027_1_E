-- FILE   batch_and_reports.sql
-- Purpose : Phase 3 - batch GPA recalculation and course report
--           with cursors

SET SERVEROUTPUT ON


CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    -- cursor FOR loop over all Active students, with their graded count
    FOR r IN (SELECT s.student_id,
                     (SELECT COUNT(e.score)
                      FROM   enrollments e
                      WHERE  e.student_id = s.student_id) AS graded
              FROM   students s
              WHERE  s.status = 'Active'
              ORDER  BY s.student_id)
    LOOP
        IF r.graded >= p_min_graded THEN
            pr_recalculate_gpa(r.student_id, v_old, v_new);

            IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : per course: instructor, seats left, number graded,
--           average score and grade distribution, then a total line
--           for each department
-- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all)
-- Rules   : R3 (via fn_seats_left), R6 (CASE in the inner loop)
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL)
IS
    -- outer cursor: the courses (explicit OPEN / FETCH / CLOSE)
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
        FROM   courses
        WHERE  p_department IS NULL
        OR     department = p_department
        ORDER  BY department, course_code;

    -- inner cursor with a parameter: the enrollments of one course
    CURSOR c_enr(p_course_id courses.course_id%TYPE) IS
        SELECT score
        FROM   enrollments
        WHERE  course_id = p_course_id;

    r_course c_courses%ROWTYPE;
    v_dept   courses.department%TYPE;   -- department being printed

    -- per course
    v_graded NUMBER; v_sum NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
    -- per department
    t_courses NUMBER := 0; t_graded NUMBER := 0; t_sum NUMBER := 0;
    t_a NUMBER := 0; t_b NUMBER := 0; t_c NUMBER := 0;
    t_d NUMBER := 0; t_f NUMBER := 0;

    -- prints the total line of the department just finished
    PROCEDURE print_total IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 96, '-'));
        DBMS_OUTPUT.PUT_LINE(RPAD('TOTAL ' || v_dept || ' (' || t_courses
                || ' courses)', 61)
            || RPAD(t_graded, 7)
            || RPAD(NVL(TO_CHAR(ROUND(t_sum / NULLIF(t_graded, 0), 2)), '-'), 8)
            || RPAD(t_a, 3) || RPAD(t_b, 3) || RPAD(t_c, 3)
            || RPAD(t_d, 3) || t_f);
        DBMS_OUTPUT.PUT_LINE(' ');
        t_courses := 0; t_graded := 0; t_sum := 0;
        t_a := 0; t_b := 0; t_c := 0; t_d := 0; t_f := 0;
    END print_total;

    PROCEDURE print_header IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || v_dept);
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30)
            || RPAD('Instructor', 15) || RPAD('Seats', 7)
            || RPAD('Graded', 7) || RPAD('Avg', 8) || 'A  B  C  D  F');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 96, '-'));
    END print_header;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO r_course;
        EXIT WHEN c_courses%NOTFOUND;

        -- new department: close the previous one, open the new one
        IF v_dept IS NULL OR r_course.department <> v_dept THEN
            IF v_dept IS NOT NULL THEN
                print_total;
            END IF;
            v_dept := r_course.department;
            print_header;
        END IF;

        v_graded := 0; v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        -- inner loop: count graded scores and each letter with CASE
        FOR r_enr IN c_enr(r_course.course_id) LOOP
            IF r_enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + r_enr.score;
                CASE
                    WHEN r_enr.score >= 90 THEN v_a := v_a + 1;
                    WHEN r_enr.score >= 80 THEN v_b := v_b + 1;
                    WHEN r_enr.score >= 70 THEN v_c := v_c + 1;
                    WHEN r_enr.score >= 60 THEN v_d := v_d + 1;
                    ELSE v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 9)
            || RPAD(r_course.course_name, 30)
            || RPAD(NVL(r_course.instructor, '-'), 15)
            || RPAD(fn_seats_left(r_course.course_id), 7)
            || RPAD(v_graded, 7)
            || RPAD(NVL(TO_CHAR(ROUND(v_sum / NULLIF(v_graded, 0), 2)), '-'), 8)
            || RPAD(v_a, 3) || RPAD(v_b, 3) || RPAD(v_c, 3)
            || RPAD(v_d, 3) || v_f);

        t_courses := t_courses + 1;
        t_graded  := t_graded + v_graded;
        t_sum     := t_sum + v_sum;
        t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
        t_d := t_d + v_d; t_f := t_f + v_f;
    END LOOP;
    CLOSE c_courses;

    IF v_dept IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('No courses found for '
            || NVL(p_department, 'any department'));
    ELSE
        print_total;   -- last department
    END IF;
END pr_course_report;
/

COLUMN object_name FORMAT A24
COLUMN object_type FORMAT A12
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- -------------------------------------------
-- Test 3.1a: default p_min_graded (1), then undo
-- -------------------------------------------
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed ' || v_changed
        || ', unchanged ' || v_unchanged);
END;
/
ROLLBACK;

-- -------------------------------------------
-- Test 3.1b: named notation p_min_graded => 3, then undo
-- -------------------------------------------
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed    => v_changed,
                            p_unchanged  => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3 graded): changed ' || v_changed
        || ', unchanged ' || v_unchanged);
END;
/
ROLLBACK;

-- -------------------------------------------
-- Test 3.2: course report three ways
-- -------------------------------------------
BEGIN
    pr_course_report('Computer Science');          -- positional
    pr_course_report(p_department => 'English');   -- named
    pr_course_report;                              -- no argument (all)
END;
/
