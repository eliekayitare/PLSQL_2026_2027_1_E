-- ============================================================================
-- SCRIPT  : 04_batch_and_reports.sql
-- Purpose : PHASE 3 - Batch processing and reports
-- Author  : Hirwa Joshua | ID: 28324
-- Depends : 01, 02, 03
-- Contains: pr_recalculate_all_gpas, pr_course_report, and a test block
-- ============================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Batch recalculates GPAs for students with at least p_min_graded courses
-- Params  : p_min_graded IN NUMBER, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Rules   : R7, R8, R9
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0; 
    p_unchanged := 0;
    
    FOR r IN (
        SELECT s.student_id, s.gpa 
        FROM students s
        WHERE (
            SELECT COUNT(*) 
            FROM enrollments e
            WHERE e.student_id = s.student_id 
              AND e.score IS NOT NULL
        ) >= p_min_graded
    ) LOOP
        v_old_gpa := r.gpa;
        pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);
        
        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Prints enrollment capacity, averages, and grade distribution by department
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : R4, R6, R8
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_course IS
        SELECT course_id, course_code, course_name, instructor
          FROM courses
         WHERE p_department IS NULL OR department = p_department
         ORDER BY course_code;
         
    CURSOR c_enroll (p_course_id NUMBER) IS
        SELECT score FROM enrollments WHERE course_id = p_course_id;
        
    v_graded NUMBER; 
    v_avg NUMBER;
    v_a NUMBER; 
    v_b NUMBER; 
    v_c NUMBER; 
    v_d NUMBER; 
    v_f NUMBER;
BEGIN
    FOR r IN c_course LOOP
        v_graded := 0; v_avg := 0; v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
        
        FOR e IN c_enroll(r.course_id) LOOP
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_avg    := v_avg + e.score;
                
                CASE fn_letter_grade(e.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;
        
        DBMS_OUTPUT.PUT_LINE(
            RPAD(r.course_code, 10) || RPAD(r.course_name, 30) ||
            ' | Instr: ' || RPAD(NVL(r.instructor, '-'), 20) ||
            ' | Seats: ' || fn_seats_left(r.course_id) ||
            ' | Graded: ' || v_graded ||
            ' | Avg: ' || ROUND(v_avg / NULLIF(v_graded, 0), 1) ||
            ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f
        );
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--- End of report ---');
END pr_course_report;
/


-----test block for the course report procedure---

DECLARE
    v_ch1 NUMBER; 
    v_un1 NUMBER; 
    v_ch2 NUMBER; 
    v_un2 NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== RUNNING BATCH GPA RECALCULATION TESTS ===');
    
    pr_recalculate_all_gpas(p_changed => v_ch1, p_unchanged => v_un1);
    DBMS_OUTPUT.PUT_LINE('Default min_graded=1 -> changed=' || v_ch1 || ' unchanged=' || v_un1);

    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_ch2, p_unchanged => v_un2);
    DBMS_OUTPUT.PUT_LINE('min_graded=3        -> changed=' || v_ch2 || ' unchanged=' || v_un2);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== RUNNING COURSE REPORT TESTS ===');
    
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report();
END;
/
