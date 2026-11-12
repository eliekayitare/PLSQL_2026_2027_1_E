-- ===========================================
-- PHASE 3: BATCH PROCESSING AND REPORTS WITH CURSORS
-- Student : Umuhoza Chanisse
-- ID      : 27769
-- ===========================================





-- =========================================================
-- PHASE 3: BATCH PROCESSING AND REPORTS WITH CURSORS
-- =========================================================


-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for all eligible Active students
-- Params  : p_min_graded IN NUMBER DEFAULT 1,
--           p_changed OUT NUMBER,
--           p_unchanged OUT NUMBER
-- Returns : No direct return; updates GPA and counts changes
-- Rules   : R1, R5
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    -- Cursor to retrieve all Active students
    CURSOR c_active_students IS
        SELECT student_id
        FROM students
        WHERE status = 'Active';

    v_graded_count NUMBER;
    v_old_gpa      NUMBER;
    v_new_gpa      NUMBER;

BEGIN
    -- Initialize counters
    p_changed := 0;
    p_unchanged := 0;

    -- Loop through all Active students
    FOR r_student IN c_active_students LOOP
        -- Count graded courses for each student
        SELECT COUNT(*)
        INTO v_graded_count
        FROM enrollments
        WHERE student_id = r_student.student_id
        AND score IS NOT NULL;
        -- Process students meeting the minimum requirement
        IF v_graded_count >= p_min_graded THEN
            -- Recalculate the student's GPA
            pr_recalculate_gpa(r_student.student_id,v_old_gpa,
                v_new_gpa);
            -- Count changed and unchanged GPAs
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END;
/




Test pr_recalculate_all_gpas:

-- ===========================================
-- TEST: pr_recalculate_all_gpas
-- Returns : Displays changed and unchanged GPA counts
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;

BEGIN
    -- TEST A: Use the default parameter (1)
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('===== TEST A: DEFAULT PARAMETER =====');
    DBMS_OUTPUT.PUT_LINE('GPAs Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs Unchanged: ' || v_unchanged);

    -- TEST B: Use named notation (minimum 3 graded courses)
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged);

    DBMS_OUTPUT.PUT_LINE('===== TEST B: MINIMUM 3 GRADED COURSES =====');
    DBMS_OUTPUT.PUT_LINE('GPAs Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs Unchanged: ' || v_unchanged);

END;
/










-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Generates course reports by department
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : Course details, seats left, graded count,
--           average score, grade distribution and totals
-- Rules   : R1, R6
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor over courses
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(TRIM(department)) = UPPER(TRIM(p_department))
        ORDER BY course_code;

    -- Parameterized inner cursor over enrollments
    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course c_courses%ROWTYPE;

    -- Course-level variables
    v_graded      NUMBER;
    v_total_score NUMBER;
    v_average     NUMBER;
    v_seats_left  NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    -- Department-level totals
    v_total_courses    NUMBER := 0;
    v_total_graded     NUMBER := 0;
    v_department_score NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('             COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('Department: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('============================================');

    -- Open explicit outer cursor
    OPEN c_courses;

    LOOP
        -- Fetch next course
        FETCH c_courses INTO v_course;

        EXIT WHEN c_courses%NOTFOUND;

        -- Initialize course-level counters
        v_graded := 0;
        v_total_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_total_courses := v_total_courses + 1;

        -- Get remaining seats
        v_seats_left := fn_seats_left(v_course.course_id);

        -- Inner parameterized cursor FOR loop
        FOR r_enrollment IN c_enrollments(v_course.course_id)
        LOOP
            IF r_enrollment.score IS NOT NULL THEN

                v_graded := v_graded + 1;
                v_total_score := v_total_score + r_enrollment.score;

                -- Count grade distribution using CASE
                CASE fn_letter_grade(r_enrollment.score)

                    WHEN 'A' THEN
                        v_a := v_a + 1;

                    WHEN 'B' THEN
                        v_b := v_b + 1;

                    WHEN 'C' THEN
                        v_c := v_c + 1;

                    WHEN 'D' THEN
                        v_d := v_d + 1;

                    WHEN 'F' THEN
                        v_f := v_f + 1;

                END CASE;

            END IF;
        END LOOP;

        -- Calculate course average
        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        -- Display course information
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course Code : ' || v_course.course_code);
        DBMS_OUTPUT.PUT_LINE('Course Name : ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor  : ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats Left  : ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Number Graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Average Score: ' || NVL(TO_CHAR(v_average), 'N/A'));

        DBMS_OUTPUT.PUT_LINE('Grade Distribution:');
        DBMS_OUTPUT.PUT_LINE(
            'A: ' || v_a ||
            ' | B: ' || v_b ||
            ' | C: ' || v_c ||
            ' | D: ' || v_d ||
            ' | F: ' || v_f
        );

        -- Accumulate department totals
        v_total_graded := v_total_graded + v_graded;
        v_department_score := v_department_score + v_total_score;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    -- Close explicit outer cursor
    CLOSE c_courses;

    -- Display department totals
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('             DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('============================================');

    DBMS_OUTPUT.PUT_LINE('Total Courses : ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total Graded  : ' || v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Department Average: ' ||
            ROUND(v_department_score / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department Average: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Grade Distribution:');
    DBMS_OUTPUT.PUT_LINE(
        'A: ' || v_total_a ||
        ' | B: ' || v_total_b ||
        ' | C: ' || v_total_c ||
        ' | D: ' || v_total_d ||
        ' | F: ' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('============================================');

EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        RAISE;
END;
/



Test:

-- ===========================================
-- TEST: pr_course_report
-- Returns : Course reports and department totals

-- ===========================================

SET SERVEROUTPUT ON;
BEGIN
    -- TEST A: Positional notation
    DBMS_OUTPUT.PUT_LINE('TEST A: COMPUTER SCIENCE');
    pr_course_report('Computer Science');

    -- TEST B: Named notation
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST B: ENGLISH');
    pr_course_report(p_department => 'English');

    -- TEST C: No argument (all departments)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST C: ALL DEPARTMENTS');
    pr_course_report;

END;
/


