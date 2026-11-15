-- =========================================================================
-- PROCEDURE: pr_recalculate_all_gpas (Phase 3.1)
-- Purpose : Iterates over all active students using a cursor FOR loop, 
--           evaluates graded course thresholds, recalculates GPA, and 
--           tracks changes.
-- Params  : p_min_graded IN NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Rules   : R7, R8
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- =========================================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_changed_count    NUMBER := 0;
    v_unchanged_count  NUMBER := 0;
    v_graded_count     NUMBER;
    v_old_gpa          STUDENTS.gpa%TYPE;
    v_new_gpa          STUDENTS.gpa%TYPE;
BEGIN
    -- Cursor FOR loop over all Active students
    FOR r_student IN (
        SELECT student_id 
          FROM students 
         WHERE UPPER(status) = 'ACTIVE'
    ) LOOP
        -- Count how many graded courses this student has
        SELECT COUNT(*)
          INTO v_graded_count
          FROM enrollments
         WHERE student_id = r_student.student_id
           AND score IS NOT NULL;
           
        -- Check if student meets the minimum graded threshold
        IF v_graded_count >= p_min_graded THEN
            -- Recalculate GPA using Phase 2.5 procedure
            pr_recalculate_gpa(
                p_student_id => r_student.student_id,
                p_old_gpa    => v_old_gpa,
                p_new_gpa    => v_new_gpa
            );
            
            -- Track whether the stored GPA changed or stayed identical[cite: 8]
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                v_changed_count := v_changed_count + 1;
            ELSE
                v_unchanged_count := v_unchanged_count + 1;
            END IF;
        END IF;
    END LOOP;
    
    -- Assign results to OUT parameters
    p_changed   := v_changed_count;
    p_unchanged := v_unchanged_count;
    
    DBMS_OUTPUT.PUT_LINE('--- Batch GPA Recalculation Report ---');
    DBMS_OUTPUT.PUT_LINE('Minimum Graded Threshold: ' || p_min_graded);
    DBMS_OUTPUT.PUT_LINE('GPAs Updated/Changed:     ' || p_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs Unchanged:           ' || p_unchanged);
    
EXCEPTION
    WHEN OTHERS THEN
        pr_log_action('BATCH_GPA_ERROR', NULL, NULL, SQLERRM);
        RAISE;
END pr_recalculate_all_gpas;
/


SET SERVEROUTPUT ON;

DECLARE
    v_chg  NUMBER;
    v_unch NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== TEST 1: Default Parameter (p_min_graded DEFAULT 1) ===');
    pr_recalculate_all_gpas(
        p_changed   => v_chg, 
        p_unchanged => v_unch
    );
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== TEST 2: Named Notation (p_min_graded => 3) ===');
    pr_recalculate_all_gpas(
        p_min_graded => 3, 
        p_changed    => v_chg, 
        p_unchanged  => v_unch
    );
END;
/


-- =========================================================================
-- PHASE 3.2: Department Course Report Procedure (Fixed)
-- Student ID: 29762 (Isano Manyovu Prince Julien)
-- =========================================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit Outer Cursor for Courses (Removed invalid 'instructor' column)
    CURSOR c_courses (cp_dept VARCHAR2) IS
        SELECT course_id, course_code, course_name, department, max_students
          FROM courses
         WHERE (cp_dept IS NULL OR UPPER(department) = UPPER(cp_dept))
         ORDER BY course_code;

    -- Inner Parameterized Cursor for Enrollments / Scores
    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT score
          FROM enrollments
         WHERE course_id = cp_course_id
           AND status IN ('ACTIVE', 'COMPLETED');

    r_course              c_courses%ROWTYPE;
    
    -- Department Summary Counters
    v_dept_total_courses  NUMBER := 0;
    v_dept_total_graded   NUMBER := 0;
    v_sum_dept_scores     NUMBER := 0;
    v_dept_score_count    NUMBER := 0;
    
    -- Course Level Variables
    v_graded_count        NUMBER;
    v_course_score_sum    NUMBER;
    v_course_avg          NUMBER;
    v_seats               NUMBER;
    v_count_a             NUMBER;
    v_count_b             NUMBER;
    v_count_c             NUMBER;
    v_count_d             NUMBER;
    v_count_f             NUMBER;
    v_letter              VARCHAR2(5);
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('ACADEMIC COURSE REPORT - DEPARTMENT: ' || NVL(UPPER(p_department), 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('============================================================');

    -- Explicitly OPEN outer cursor
    OPEN c_courses(p_department);
    LOOP
        -- Explicitly FETCH outer cursor
        FETCH c_courses INTO r_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_dept_total_courses := v_dept_total_courses + 1;
        
        -- Initialize counters for this course
        v_graded_count     := 0;
        v_course_score_sum := 0;
        v_count_a          := 0;
        v_count_b          := 0;
        v_count_c          := 0;
        v_count_d          := 0;
        v_count_f          := 0;

        -- Get seats left using Phase 1 function
        v_seats := fn_seats_left(r_course.course_id);

        -- Process Inner Parameterized Cursor over enrollments
        FOR r_enroll IN c_enrollments(r_course.course_id) LOOP
            IF r_enroll.score IS NOT NULL THEN
                v_graded_count     := v_graded_count + 1;
                v_course_score_sum := v_course_score_sum + r_enroll.score;
                
                v_sum_dept_scores  := v_sum_dept_scores + r_enroll.score;
                v_dept_score_count := v_dept_score_count + 1;

                -- Grade distribution counted with CASE inside inner loop
                v_letter := fn_letter_grade(r_enroll.score);
                CASE v_letter
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    WHEN 'F' THEN v_count_f := v_count_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        v_dept_total_graded := v_dept_total_graded + v_graded_count;

        IF v_graded_count > 0 THEN
            v_course_avg := ROUND(v_course_score_sum / v_graded_count, 2);
        ELSE
            v_course_avg := 0;
        END IF;

        -- Print Course Details
        DBMS_OUTPUT.PUT_LINE('Course: ' || r_course.course_code || ' - ' || r_course.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor   : TBA');
        DBMS_OUTPUT.PUT_LINE('  Seats Left   : ' || v_seats);
        DBMS_OUTPUT.PUT_LINE('  Number Graded: ' || v_graded_count);
        DBMS_OUTPUT.PUT_LINE('  Average Score: ' || v_course_avg);
        DBMS_OUTPUT.PUT_LINE('  Distribution : [A: ' || v_count_a || ' | B: ' || v_count_b || ' | C: ' || v_count_c || ' | D: ' || v_count_d || ' | F: ' || v_count_f || ']');
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END LOOP;
    
    -- Explicitly CLOSE outer cursor
    CLOSE c_courses;

    -- Department Summary Totals Line
    DBMS_OUTPUT.PUT_LINE('--- DEPARTMENT SUMMARY TOTALS ---');
    DBMS_OUTPUT.PUT_LINE('Total Courses Processed : ' || v_dept_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total Students Graded   : ' || v_dept_total_graded);
    IF v_dept_score_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Overall Dept Avg Score  : ' || ROUND(v_sum_dept_scores / v_dept_score_count, 2));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall Dept Avg Score  : 0');
    END IF;
    DBMS_OUTPUT.PUT_LINE('============================================================');
    
EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        pr_log_action('COURSE_REPORT_ERROR', NULL, NULL, SQLERRM);
        RAISE;
END pr_course_report;
/