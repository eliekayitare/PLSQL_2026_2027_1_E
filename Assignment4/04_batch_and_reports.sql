-- ============================================================================
-- SCRIPT  : 04_batch_and_reports.sql
-- PURPOSE : Phase 3 - Batch Processing and Reports with Cursors
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : batch recalculates GPAs for all active students with minimum graded courses
-- Params   : p_min_graded IN NUMBER DEFAULT 1
--            p_changed    OUT NUMBER
--            p_unchanged  OUT NUMBER
-- Rules    : R7, R8
-- Author   : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_graded_count NUMBER;
    v_old_gpa      students.gpa%TYPE;
    v_new_gpa      students.gpa%TYPE;

    -- Cursor FOR loop over all Active students
    CURSOR cur_active_students IS
        SELECT student_id, gpa
        FROM students
        WHERE status = 'Active'
        ORDER BY student_id;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r_student IN cur_active_students LOOP
        -- Count how many graded courses the student has
        SELECT COUNT(*)
        INTO v_graded_count
        FROM enrollments
        WHERE student_id = r_student.student_id
          AND score IS NOT NULL;

        -- Process student if they meet the minimum graded courses threshold
        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r_student.student_id, v_old_gpa, v_new_gpa);

            IF v_old_gpa <> v_new_gpa OR (v_old_gpa IS NULL AND v_new_gpa IS NOT NULL) THEN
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
-- Purpose  : prints course enrollment, seats, and grade distribution report by department
-- Params   : p_department IN VARCHAR2 DEFAULT NULL
-- Rules    : R3, R6
-- Author   : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor over courses of the department (or all departments if NULL)
    CURSOR cur_courses IS
        SELECT course_id, course_code, course_name, instructor, department
        FROM courses
        WHERE p_department IS NULL OR UPPER(department) = UPPER(p_department)
        ORDER BY department, course_code;

    -- Inner cursor with a parameter (p_course_id) over course enrollments
    CURSOR cur_enrollments(cp_course_id courses.course_id%TYPE) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = cp_course_id;

    v_course_rec cur_courses%ROWTYPE;
    v_seats      NUMBER;

    -- Course-level counters
    v_c_graded    NUMBER;
    v_c_sum_score NUMBER;
    v_c_avg       NUMBER;
    v_c_a         NUMBER;
    v_c_b         NUMBER;
    v_c_c         NUMBER;
    v_c_d         NUMBER;
    v_c_f         NUMBER;

    -- Department-level totals
    v_current_dept VARCHAR2(50) := NULL;
    v_d_courses    NUMBER := 0;
    v_d_graded     NUMBER := 0;
    v_d_sum_score  NUMBER := 0;
    v_d_avg        NUMBER;
    v_d_a          NUMBER := 0;
    v_d_b          NUMBER := 0;
    v_d_c          NUMBER := 0;
    v_d_d          NUMBER := 0;
    v_d_f          NUMBER := 0;

    -- Procedure to print department summary line
    PROCEDURE print_dept_total(
        p_dept_name IN VARCHAR2,
        p_num_courses IN NUMBER,
        p_graded IN NUMBER,
        p_sum_score IN NUMBER,
        p_a IN NUMBER, p_b IN NUMBER, p_c IN NUMBER, p_d IN NUMBER, p_f IN NUMBER
    ) IS
        v_avg_score NUMBER;
    BEGIN
        v_avg_score := CASE WHEN p_graded > 0 THEN ROUND(p_sum_score / p_graded, 1) ELSE NULL END;
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'DEPARTMENT TOTAL (' || p_dept_name || '): ' ||
            p_num_courses || ' Courses | Graded: ' || p_graded || ' | Avg: ' ||
            NVL(TO_CHAR(v_avg_score, 'FM990.0'), 'N/A') || ' | Distribution: ' ||
            'A=' || p_a || ' B=' || p_b || ' C=' || p_c || ' D=' || p_d || ' F=' || p_f
        );
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------------------------------------------');
    END print_dept_total;

BEGIN
    -- Explicit outer cursor lifecycle: OPEN
    OPEN cur_courses;

    LOOP
        -- Explicit outer cursor lifecycle: FETCH
        FETCH cur_courses INTO v_course_rec;
        EXIT WHEN cur_courses%NOTFOUND;

        -- If department changed and we already printed rows, print total for previous department
        IF v_current_dept IS NOT NULL AND v_current_dept <> v_course_rec.department THEN
            print_dept_total(v_current_dept, v_d_courses, v_d_graded, v_d_sum_score, v_d_a, v_d_b, v_d_c, v_d_d, v_d_f);
            -- Reset department totals
            v_d_courses   := 0;
            v_d_graded    := 0;
            v_d_sum_score := 0;
            v_d_a := 0; v_d_b := 0; v_d_c := 0; v_d_d := 0; v_d_f := 0;
        END IF;

        IF v_current_dept IS NULL OR v_current_dept <> v_course_rec.department THEN
            v_current_dept := v_course_rec.department;
            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE('=== DEPARTMENT: ' || v_current_dept || ' ===');
        END IF;

        -- Calculate remaining seats using helper function fn_seats_left
        v_seats := fn_seats_left(v_course_rec.course_id);

        -- Reset course-level counters
        v_c_graded    := 0;
        v_c_sum_score := 0;
        v_c_a := 0; v_c_b := 0; v_c_c := 0; v_c_d := 0; v_c_f := 0;

        -- Inner cursor over enrollments for this specific course
        FOR r_enr IN cur_enrollments(v_course_rec.course_id) LOOP
            IF r_enr.score IS NOT NULL THEN
                v_c_graded    := v_c_graded + 1;
                v_c_sum_score := v_c_sum_score + r_enr.score;
            END IF;

            -- Count grades using a CASE expression inside inner loop
            CASE NVL(r_enr.grade, fn_letter_grade(r_enr.score))
                WHEN 'A' THEN v_c_a := v_c_a + 1;
                WHEN 'B' THEN v_c_b := v_c_b + 1;
                WHEN 'C' THEN v_c_c := v_c_c + 1;
                WHEN 'D' THEN v_c_d := v_c_d + 1;
                WHEN 'F' THEN v_c_f := v_c_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;

        v_c_avg := CASE WHEN v_c_graded > 0 THEN ROUND(v_c_sum_score / v_c_graded, 1) ELSE NULL END;

        -- Print course row
        DBMS_OUTPUT.PUT_LINE(
            RPAD(v_course_rec.course_code, 8) || ' | ' ||
            RPAD(v_course_rec.course_name, 28) || ' | ' ||
            RPAD(NVL(v_course_rec.instructor, 'TBD'), 16) || ' | Seats: ' ||
            LPAD(NVL(TO_CHAR(v_seats), 'N/A'), 2) || ' | Graded: ' ||
            LPAD(TO_CHAR(v_c_graded), 2) || ' | Avg: ' ||
            LPAD(NVL(TO_CHAR(v_c_avg, 'FM990.0'), 'N/A'), 5) || ' | ' ||
            'A=' || v_c_a || ' B=' || v_c_b || ' C=' || v_c_c || ' D=' || v_c_d || ' F=' || v_c_f
        );

        -- Accumulate department totals
        v_d_courses   := v_d_courses + 1;
        v_d_graded    := v_d_graded + v_c_graded;
        v_d_sum_score := v_d_sum_score + v_c_sum_score;
        v_d_a := v_d_a + v_c_a;
        v_d_b := v_d_b + v_c_b;
        v_d_c := v_d_c + v_c_c;
        v_d_d := v_d_d + v_c_d;
        v_d_f := v_d_f + v_c_f;
    END LOOP;

    -- Explicit outer cursor lifecycle: CLOSE
    CLOSE cur_courses;

    -- Print department total for the last processed department
    IF v_current_dept IS NOT NULL THEN
        print_dept_total(v_current_dept, v_d_courses, v_d_graded, v_d_sum_score, v_d_a, v_d_b, v_d_c, v_d_d, v_d_f);
    END IF;
END pr_course_report;
/

-- ============================================================================
-- Verification Blocks
-- ============================================================================

-- 1. Test pr_recalculate_all_gpas
-- Call twice: once with default parameter, once with named notation (p_min_graded => 3)
DECLARE
    v_changed_def   NUMBER;
    v_unchanged_def NUMBER;
    v_changed_min3   NUMBER;
    v_unchanged_min3 NUMBER;
BEGIN
    -- Call with default (p_min_graded = 1)
    pr_recalculate_all_gpas(p_changed => v_changed_def, p_unchanged => v_unchanged_def);
    DBMS_OUTPUT.PUT_LINE('Default Call (min 1): Changed = ' || v_changed_def || ', Unchanged = ' || v_unchanged_def);

    -- Rollback before second test so initial state is preserved
    ROLLBACK;

    -- Call with named notation (p_min_graded => 3)
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed_min3, p_unchanged => v_unchanged_min3);
    DBMS_OUTPUT.PUT_LINE('Named Call (min 3)  : Changed = ' || v_changed_min3 || ', Unchanged = ' || v_unchanged_min3);

    -- Safe rollback
    ROLLBACK;
END;
/

-- 2. Test pr_course_report
-- Call 1: Positional notation for 'Computer Science'
-- Call 2: Named notation for 'English'
-- Call 3: No argument (all departments)
BEGIN
    DBMS_OUTPUT.PUT_LINE('>>> TEST 1: Positional notation for Computer Science <<<');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> TEST 2: Named notation for English <<<');
    pr_course_report(p_department => 'English');

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> TEST 3: No argument (All Departments) <<<');
    pr_course_report;
END;
/
