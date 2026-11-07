-- ============================================================================
-- SCRIPT  : 04_batch_and_reports.sql
-- PURPOSE : Batch procedures using cursors for recalculating GPAs and generating course reports
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R7, R8, R9
-- ============================================================================

-- ============================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : Uses a cursor FOR loop over Active students with >= p_min_graded
--            graded courses, calls pr_recalculate_gpa, tracks changed/unchanged.
-- Params   : p_min_graded IN NUMBER DEFAULT 1
--            p_changed   OUT NUMBER
--            p_unchanged OUT NUMBER
-- Rules    : R7, R8, R9
-- Author   : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    CURSOR c_active_students IS
        SELECT s.student_id
          FROM students s
          JOIN enrollments e ON s.student_id = e.student_id
         WHERE s.status = 'Active'
           AND e.score IS NOT NULL
         GROUP BY s.student_id
        HAVING COUNT(e.score) >= p_min_graded;

    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r IN c_active_students LOOP
        pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);
        
        -- Standard PL/SQL check for GPA change (handling NULL values)
        IF (v_old_gpa IS NULL AND v_new_gpa IS NOT NULL) OR
           (v_old_gpa IS NOT NULL AND v_new_gpa IS NULL) OR
           (v_old_gpa <> v_new_gpa) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

SHOW ERRORS PROCEDURE pr_recalculate_all_gpas;

-- ============================================================================
-- PROCEDURE: pr_course_report
-- Purpose  : Explicit outer cursor (OPEN/FETCH/CLOSE) for courses and parameterized
--            inner cursor for enrollments with grade distribution using CASE.
-- Params   : p_department IN VARCHAR2 DEFAULT NULL
-- Rules    : R8, R9
-- Author   : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    -- Explicit outer cursor over courses
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
          FROM courses
         WHERE p_department IS NULL OR department = p_department
         ORDER BY course_code;

    -- Parameterized inner cursor over course enrollments
    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT score, grade
          FROM enrollments
         WHERE course_id = cp_course_id;

    v_course_rec      c_courses%ROWTYPE;
    v_dept_courses    NUMBER := 0;
    v_dept_enrolled   NUMBER := 0;
    
    -- Course specific metrics
    v_seats_left      NUMBER;
    v_graded_count    NUMBER;
    v_score_sum       NUMBER;
    v_count_a         NUMBER;
    v_count_b         NUMBER;
    v_count_c         NUMBER;
    v_count_d         NUMBER;
    v_count_f         NUMBER;
    v_avg_score       NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE ENROLLMENT AND ACADEMIC REPORT - DEPARTMENT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('================================================================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_rec;
        EXIT WHEN c_courses%NOTFOUND;

        v_dept_courses := v_dept_courses + 1;
        v_seats_left   := fn_seats_left(v_course_rec.course_id);
        
        -- Reset counters for inner loop
        v_graded_count := 0;
        v_score_sum    := 0;
        v_count_a      := 0;
        v_count_b      := 0;
        v_count_c      := 0;
        v_count_d      := 0;
        v_count_f      := 0;

        FOR e_rec IN c_enrollments(v_course_rec.course_id) LOOP
            v_dept_enrolled := v_dept_enrolled + 1;
            
            IF e_rec.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_sum    := v_score_sum + e_rec.score;
                
                CASE e_rec.grade
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    WHEN 'F' THEN v_count_f := v_count_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        IF v_graded_count > 0 THEN
            v_avg_score := ROUND(v_score_sum / v_graded_count, 2);
        ELSE
            v_avg_score := NULL;
        END IF;

        -- Print Course Details
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_rec.course_code || ' - ' || v_course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course_rec.instructor || ' | Seats Left: ' || NVL(TO_CHAR(v_seats_left), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded_count || ' | Avg Score: ' || NVL(TO_CHAR(v_avg_score, '990.99'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Grade Distribution -> A:' || v_count_a || ' B:' || v_count_b || ' C:' || v_count_c || ' D:' || v_count_d || ' F:' || v_count_f);
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------------------------------');
    END LOOP;
    CLOSE c_courses;

    -- Department Summary Line
    DBMS_OUTPUT.PUT_LINE('TOTAL FOR ' || NVL(p_department, 'ALL DEPARTMENTS') || ': ' || v_dept_courses || ' Courses Processed, ' || v_dept_enrolled || ' Total Enrollments');
    DBMS_OUTPUT.PUT_LINE('================================================================================================');
END pr_course_report;
/

SHOW ERRORS PROCEDURE pr_course_report;

-- ----------------------------------------------------------------------------
-- Verification & Demonstration Execution Block (Phase 3 Requirements)
-- ----------------------------------------------------------------------------
SET SERVEROUTPUT ON;
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== TESTING 3.1: pr_recalculate_all_gpas ===');
    
    -- Call 1: Default notation (p_min_graded = 1)
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default Call (p_min_graded => 1): Changed = ' || v_changed || ', Unchanged = ' || v_unchanged);

    -- Call 2: Named notation (p_min_graded => 3)
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named Call   (p_min_graded => 3): Changed = ' || v_changed || ', Unchanged = ' || v_unchanged);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== TESTING 3.2: pr_course_report ===');
    
    -- Call 1: Positional notation for 'Computer Science'
    pr_course_report('Computer Science');
    
    -- Call 2: Named notation for 'English'
    pr_course_report(p_department => 'English');
    
    -- Call 3: No argument (All Departments)
    pr_course_report();
END;
/