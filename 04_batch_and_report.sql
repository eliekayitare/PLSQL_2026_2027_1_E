SET SERVEROUTPUT ON

--Q3.1 ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the GPA of every Active student who has at least
--            p_min_graded graded courses, and counts changed / unchanged GPAs
-- Params   : p_min_graded IN  NUMBER DEFAULT 1
--            p_changed    OUT NUMBER
--            p_unchanged  OUT NUMBER
-- Rules    : R7 and R8 (via pr_recalculate_gpa), R9 (no COMMIT or ROLLBACK)
-- Author   : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,            -- minimum number of graded courses
    p_changed    OUT NUMBER,                      -- how many GPAs changed
    p_unchanged  OUT NUMBER                       -- how many GPAs stayed the same
)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    -- cursor FOR loop over all Active students, with their number of graded courses
    FOR r IN (SELECT s.student_id,
                     (SELECT COUNT(*)
                      FROM   enrollments e
                      WHERE  e.student_id = s.student_id
                      AND    e.score IS NOT NULL) AS graded
              FROM   students s
              WHERE  s.status = 'Active'
              ORDER  BY s.student_id)
    LOOP
        IF r.graded >= p_min_graded THEN          -- only students with enough graded courses
            pr_recalculate_gpa(r.student_id, v_old, v_new);   -- reuse the GPA logic (R7, R8)

            IF (v_old IS NULL AND v_new IS NULL) OR v_old = v_new THEN
                p_unchanged := p_unchanged + 1;   -- GPA stayed the same
            ELSE
                p_changed := p_changed + 1;       -- GPA was updated
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- Test block: one call with the default, one call with named notation
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- 1) p_min_graded left out, so the default (1) is used; OUT parameters passed by name
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1): changed=' || v_changed || ', unchanged=' || v_unchanged);
    ROLLBACK;   -- so the second call starts from the same data

    -- 2) named notation with p_min_graded => 3
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3)  : changed=' || v_changed || ', unchanged=' || v_unchanged);
    ROLLBACK;
END;
/

-- Comment: pr_recalculate_all_gpas uses a cursor FOR loop over all Active students and
-- calls pr_recalculate_gpa for each student who has at least p_min_graded graded courses.
-- It counts how many GPAs changed and how many stayed the same and returns the two
-- numbers in the OUT parameters. In the test I called it twice, once with the default
-- value of p_min_graded and once with named notation (p_min_graded => 3), and I used
-- ROLLBACK between the calls so both started from the same data. The procedure itself
-- never commits (R9).

SET SERVEROUTPUT ON

--Q 3.2 ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the GPA of every Active student who has at least
--            p_min_graded graded courses, and counts changed / unchanged GPAs
-- Params   : p_min_graded IN  NUMBER DEFAULT 1
--            p_changed    OUT NUMBER
--            p_unchanged  OUT NUMBER
-- Rules    : R7 and R8 (via pr_recalculate_gpa), R9 (no COMMIT or ROLLBACK)
-- Author   : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,            -- minimum number of graded courses
    p_changed    OUT NUMBER,                      -- how many GPAs changed
    p_unchanged  OUT NUMBER                       -- how many GPAs stayed the same
)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    -- cursor FOR loop over all Active students, with their number of graded courses
    FOR r IN (SELECT s.student_id,
                     (SELECT COUNT(*)
                      FROM   enrollments e
                      WHERE  e.student_id = s.student_id
                      AND    e.score IS NOT NULL) AS graded
              FROM   students s
              WHERE  s.status = 'Active'
              ORDER  BY s.student_id)
    LOOP
        IF r.graded >= p_min_graded THEN          -- only students with enough graded courses
            pr_recalculate_gpa(r.student_id, v_old, v_new);   -- reuse the GPA logic (R7, R8)

            IF (v_old IS NULL AND v_new IS NULL) OR v_old = v_new THEN
                p_unchanged := p_unchanged + 1;   -- GPA stayed the same
            ELSE
                p_changed := p_changed + 1;       -- GPA was updated
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- Test block: one call with the default, one call with named notation
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- 1) p_min_graded left out, so the default (1) is used; OUT parameters passed by name
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1): changed=' || v_changed || ', unchanged=' || v_unchanged);
    ROLLBACK;   -- so the second call starts from the same data

    -- 2) named notation with p_min_graded => 3
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3)  : changed=' || v_changed || ', unchanged=' || v_unchanged);
    ROLLBACK;
END;
/

-- Comment: pr_recalculate_all_gpas uses a cursor FOR loop over all Active students and
-- calls pr_recalculate_gpa for each student who has at least p_min_graded graded courses.
-- It counts how many GPAs changed and how many stayed the same and returns the two
-- numbers in the OUT parameters. In the test I called it twice, once with the default
-- value of p_min_graded and once with named notation (p_min_graded => 3), and I used
-- ROLLBACK between the calls so both started from the same data. The procedure itself
-- never commits (R9).
