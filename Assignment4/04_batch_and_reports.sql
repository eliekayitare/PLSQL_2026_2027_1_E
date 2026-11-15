    
-- Phase 3: Batch processing and reports with cursors (recap)
SET SERVEROUTPUT ON;
    
    -- PHASE 3.1: PR_RECALCULATE_ALL_GPAS
    
    -- Purpose: Recalculate GPA for active students who have at least the required number of graded enrollments.
    
    -- Parameters: p_min_graded IN NUMBER DEFAULT 1
                -- p_changed    OUT NUMBER
                -- p_unchanged  OUT NUMBER
    -- Return value:None. Results are returned through OUT parameters.
    -- Business rules: R7, R8 and R9, with GPA calculation and logging delegated to PR_RECALCULATE_GPA.
    -- Author: [Muhirwa Cyusa Brillant] | Student ID: [29609]
    -- ============================================================
    
    CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
        p_min_graded IN NUMBER DEFAULT 1,
        p_changed    OUT NUMBER,
        p_unchanged  OUT NUMBER
    )
    IS
        CURSOR c_students IS
            SELECT s.student_id,
                   COUNT(e.score) AS graded_count
            FROM students s
            LEFT JOIN enrollments e
                ON e.student_id = s.student_id
            WHERE s.status = 'Active'
            GROUP BY s.student_id;
    
        v_old_gpa students.gpa%TYPE;
        v_new_gpa students.gpa%TYPE;
        v_min_graded NUMBER := NVL(p_min_graded, 1);
    
    BEGIN
        p_changed := 0;
        p_unchanged := 0;
    
        FOR r_student IN c_students LOOP
    
            IF r_student.graded_count >= v_min_graded THEN
    
                pr_recalculate_gpa(
                    p_student_id => r_student.student_id,
                    p_old_gpa    => v_old_gpa,
                    p_new_gpa    => v_new_gpa
                );
    
                IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                    p_changed := p_changed + 1;
                ELSE
                    p_unchanged := p_unchanged + 1;
                END IF;
    
            END IF;
    
        END LOOP;
    
    END;
    /
    
    SHOW ERRORS PROCEDURE pr_recalculate_all_gpas;


-- ============================================================
-- PHASE 3.2: PR_COURSE_REPORT
--
-- Purpose: Display a report for courses in a selected department or for all departments when the parameter is NULL.

-- Parameter: p_department IN VARCHAR2 DEFAULT NULL
-- Return value: None. The report is displayed using DBMS_OUTPUT.

-- Business rules: R9.

-- Author: [Muhirwa Cyusa Brillant]|Student ID: [29609]
-- ============================================================

   
SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT c.course_id,
               c.course_code,
               c.course_name,
               c.instructor,
               d.department_name
        FROM courses c
        JOIN departments d
          ON UPPER(d.department_name) = UPPER(c.department)
        WHERE p_department IS NULL
           OR UPPER(d.department_name) = UPPER(p_department)
        ORDER BY d.department_name, c.course_code;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT e.score
        FROM enrollments e
        WHERE e.course_id = p_course_id
          AND e.status = 'Active';

    v_course_id       courses.course_id%TYPE;
    v_course_code     courses.course_code%TYPE;
    v_course_name     courses.course_name%TYPE;
    v_instructor      courses.instructor%TYPE;
    v_department_name departments.department_name%TYPE;
    v_score           enrollments.score%TYPE;

    v_graded       NUMBER;
    v_total_score  NUMBER;
    v_average      NUMBER;
    v_a            NUMBER;
    v_b            NUMBER;
    v_c            NUMBER;
    v_d            NUMBER;
    v_f            NUMBER;

    v_course_count      NUMBER := 0;
    v_department_graded NUMBER := 0;
    v_department_score  NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE(
        'Department filter: ' ||
        NVL(p_department, 'ALL DEPARTMENTS')
    );
    DBMS_OUTPUT.PUT_LINE(
        '------------------------------------------------------------'
    );

    OPEN c_courses;

    LOOP
        FETCH c_courses
        INTO v_course_id,
             v_course_code,
             v_course_name,
             v_instructor,
             v_department_name;

        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        OPEN c_enrollments(v_course_id);

        LOOP
            FETCH c_enrollments INTO v_score;
            EXIT WHEN c_enrollments%NOTFOUND;

            IF v_score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + v_score;

                CASE fn_letter_grade(v_score)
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

        CLOSE c_enrollments;

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_course_code || ' - ' || v_course_name ||
            ' | Department: ' || v_department_name ||
            ' | Instructor: ' || NVL(v_instructor, 'Not assigned') ||
            ' | Seats left: ' ||
                NVL(TO_CHAR(fn_seats_left(v_course_id)), 'N/A') ||
            ' | Graded: ' || TO_CHAR(v_graded) ||
            ' | Average: ' || NVL(TO_CHAR(v_average), 'N/A') ||
            ' | A=' || v_a ||
            ' B=' || v_b ||
            ' C=' || v_c ||
            ' D=' || v_d ||
            ' F=' || v_f
        );

        v_course_count := v_course_count + 1;
        v_department_graded := v_department_graded + v_graded;
        v_department_score := v_department_score + v_total_score;
    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE(
        '------------------------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Report total: courses=' || v_course_count ||
        ', graded enrollments=' || v_department_graded ||
        ', average score=' ||
        CASE
            WHEN v_department_graded > 0 THEN
                TO_CHAR(
                    ROUND(
                        v_department_score / v_department_graded,
                        2
                    )
                )
            ELSE
                'N/A'
        END
    );

EXCEPTION
    WHEN OTHERS THEN
        IF c_enrollments%ISOPEN THEN
            CLOSE c_enrollments;
        END IF;

        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;

        RAISE;
END;
/

SHOW ERRORS PROCEDURE pr_course_report;




-- TEST PHASE 3.1: BATCH GPA RECALCULATION

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- Test with the default minimum.
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'Default minimum: changed=' || v_changed ||
        ', unchanged=' || v_unchanged
    );

    -- Test with a minimum of three graded enrollments.
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'Minimum 3 graded: changed=' || v_changed ||
        ', unchanged=' || v_unchanged
    );
END;
/

-- TEST PHASE 3.2: COURSE REPORTS

BEGIN
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/


