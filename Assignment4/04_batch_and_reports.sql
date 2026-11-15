
-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Update GPAs for active students
-- Params  : p_min_graded IN DEFAULT 1
--           p_changed OUT
--           p_unchanged OUT
-- Rules   : R7, R8, R9
-- Author  : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR s IN (
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
        AND (
            SELECT COUNT(*)
            FROM enrollments e
            WHERE e.student_id = s.student_id
            AND e.score IS NOT NULL
        ) >= p_min_graded
    )
    LOOP
        pr_recalculate_gpa(s.student_id, v_old, v_new);

        IF v_old = v_new OR
           (v_old IS NULL AND v_new IS NULL) THEN
            p_unchanged := p_unchanged + 1;
        ELSE
            p_changed := p_changed + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- TEST QUESTION 3.1
SET SERVEROUTPUT ON;

SAVEPOINT batch_test;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- Test using default value
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'Default - Changed: ' || v_changed ||
        ', Unchanged: ' || v_unchanged
    );

    -- Test using named notation
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'Minimum 3 - Changed: ' || v_changed ||
        ', Unchanged: ' || v_unchanged
    );
END;
/

ROLLBACK TO batch_test;


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose: Display courses and grade reports
-- Uses: Explicit and parameterized cursors
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Outer cursor: get courses
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name,
               instructor, department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY department, course_code;

    -- Inner cursor: get course enrollments
    CURSOR c_enrollments(p_course_id NUMBER) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course c_courses%ROWTYPE;

    v_graded NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;
    v_dept_total NUMBER := 0;
    v_current_dept VARCHAR2(100);
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT =====');

    -- Open outer cursor
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        -- Print total when department changes
        IF v_current_dept IS NOT NULL
           AND v_current_dept <> v_course.department THEN
            DBMS_OUTPUT.PUT_LINE(
                'Department total: ' || v_dept_total
            );
            v_dept_total := 0;
        END IF;

        IF v_current_dept IS NULL
           OR v_current_dept <> v_course.department THEN
            v_current_dept := v_course.department;
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_current_dept
            );
        END IF;

        v_dept_total := v_dept_total + 1;

        -- Reset counters for each course
        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        -- Inner cursor
        FOR e IN c_enrollments(v_course.course_id)
        LOOP
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + e.score;

                CASE e.grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        -- Calculate average
        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        -- Display course information
        DBMS_OUTPUT.PUT_LINE('------------------------');
        DBMS_OUTPUT.PUT_LINE(
            v_course.course_code || ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || v_course.instructor
        );
        DBMS_OUTPUT.PUT_LINE(
            'Seats left: ' || fn_seats_left(v_course.course_id)
        );
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE(
            'Average: ' || NVL(TO_CHAR(v_average), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'A=' || v_a || ' B=' || v_b ||
            ' C=' || v_c || ' D=' || v_d ||
            ' F=' || v_f
        );
    END LOOP;

    CLOSE c_courses;

    -- Print final department total
    IF v_current_dept IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Department total: ' || v_dept_total
        );
    END IF;
END pr_course_report;
/

-- ===========================================
-- TEST QUESTION 3.2
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- Positional notation
BEGIN
    pr_course_report('Computer Science');
END;
/

-- Named notation
BEGIN
    pr_course_report(p_department => 'English');
END;
/

-- Default parameter: all departments
BEGIN
    pr_course_report;
END;
/
