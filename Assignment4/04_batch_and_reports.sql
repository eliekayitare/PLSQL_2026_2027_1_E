-- ============================================================
-- PHASE 3: Batch processing and reports with cursors
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at
--           least p_min_graded graded courses, using pr_recalculate_gpa
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER (GPAs that changed)
--           p_unchanged  OUT NUMBER (GPAs that stayed the same)
-- Rules   : R7, R9
-- Author  : Keza Edwina | ID: 28073
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r IN (SELECT s.student_id,
                     (SELECT COUNT(e.score)
                      FROM   enrollments e
                      WHERE  e.student_id = s.student_id) AS graded_count
              FROM   students s
              WHERE  s.status = 'Active'
              ORDER  BY s.student_id)
    LOOP
        IF r.graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r.student_id, v_old, v_new);

            IF (v_old IS NULL AND v_new IS NULL) OR v_new = v_old THEN
                p_unchanged := p_unchanged + 1;
            ELSE
                p_changed := p_changed + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a report per course (instructor, seats left, number
--           graded, average score, grade distribution) and a total line
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
--           (NULL means all departments)
-- Rules   : R3 (through fn_seats_left), R6 (grades stored by R6), R9
-- Author  : Keza Edwina | ID: 28073
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN courses.department%TYPE DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM   courses
        WHERE  p_department IS NULL OR department = p_department
        ORDER  BY course_code;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
        FROM   enrollments
        WHERE  course_id = p_course_id;

    v_course  c_courses%ROWTYPE;

    -- per course
    v_graded  NUMBER;
    v_sum     NUMBER;
    v_a       NUMBER;
    v_b       NUMBER;
    v_c       NUMBER;
    v_d       NUMBER;
    v_f       NUMBER;

    -- department total
    t_courses NUMBER := 0;
    t_enrolled NUMBER := 0;
    t_graded  NUMBER := 0;
    t_sum     NUMBER := 0;
    t_a       NUMBER := 0;
    t_b       NUMBER := 0;
    t_c       NUMBER := 0;
    t_d       NUMBER := 0;
    t_f       NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'All departments'));
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0;
        v_sum    := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
        t_courses := t_courses + 1;

        FOR r IN c_enrollments(v_course.course_id) LOOP
            t_enrolled := t_enrolled + 1;

            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + r.score;
            END IF;

            CASE r.grade
                WHEN 'A' THEN v_a := v_a + 1;
                WHEN 'B' THEN v_b := v_b + 1;
                WHEN 'C' THEN v_c := v_c + 1;
                WHEN 'D' THEN v_d := v_d + 1;
                WHEN 'F' THEN v_f := v_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;

        t_graded := t_graded + v_graded;
        t_sum    := t_sum + v_sum;
        t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
        t_d := t_d + v_d; t_f := t_f + v_f;

        DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor : ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('  Seats left : ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded
                             || ' | Average: '
                             || CASE WHEN v_graded > 0
                                     THEN TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00')
                                     ELSE 'N/A' END);
        DBMS_OUTPUT.PUT_LINE('  Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c
                             || ' D=' || v_d || ' F=' || v_f);
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'All departments')
                         || ': courses=' || t_courses
                         || ', enrollments=' || t_enrolled
                         || ', graded=' || t_graded
                         || ', average='
                         || CASE WHEN t_graded > 0
                                 THEN TO_CHAR(ROUND(t_sum / t_graded, 2), 'FM990.00')
                                 ELSE 'N/A' END
                         || ', A=' || t_a || ' B=' || t_b || ' C=' || t_c
                         || ' D=' || t_d || ' F=' || t_f);
END pr_course_report;
/

-- ------------------------------------------------------------
-- Tests: pr_recalculate_all_gpas
-- Each call is followed by ROLLBACK (R9: the caller decides), so the
-- second call starts from the same data as the first one.
-- ------------------------------------------------------------
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- with the default p_min_graded (1)
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed=' || v_changed
                         || ', unchanged=' || v_unchanged);
    ROLLBACK;

    -- named notation
    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed    => v_changed,
                            p_unchanged  => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3 graded)  : changed=' || v_changed
                         || ', unchanged=' || v_unchanged);
    ROLLBACK;
END;
/

-- ------------------------------------------------------------
-- Tests: pr_course_report
-- ------------------------------------------------------------
BEGIN
    pr_course_report('Computer Science');             -- positional
    pr_course_report(p_department => 'English');      -- named
    pr_course_report;                                 -- no argument
END;
/
