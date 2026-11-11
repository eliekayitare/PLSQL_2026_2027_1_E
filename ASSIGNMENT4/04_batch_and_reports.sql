batch and reports

code:

SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/ 

SELECT
    fn_student_average(1001) AS average_score,
    ROUND(fn_student_average(1001) / 25, 2) AS calculated_gpa
FROM dual;

SELECT *
FROM registrar_log
WHERE action = 'GPA_UPDATE'
ORDER BY log_id DESC;
-- This procedure is created to recalculate a student's
-- GPA using the average score from their graded courses.
-- First, it gets the student's current GPA and calculates
-- the average score. Then it divides the average by 25
-- and rounds the result to two decimal places. If the
-- GPA is different from the old one, it updates the
-- STUDENTS table and records the change in REGISTRAR_LOG.
-- If the student has no graded courses, the current GPA
-- remains unchanged. 

--Procedure 3.1: pr_recalculate_all_gpas.
Code:

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR s IN (
        SELECT st.student_id, COUNT(e.score) AS graded_count
        FROM students st
        JOIN enrollments e
            ON st.student_id = e.student_id
        WHERE st.status = 'Active'
          AND e.score IS NOT NULL
        GROUP BY st.student_id
        HAVING COUNT(e.score) >= p_min_graded
    )
    LOOP
        pr_recalculate_gpa(
            s.student_id,
            v_old_gpa,
            v_new_gpa
        );

        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END;
/
-- This procedure is created to recalculate the GPA
-- for all Active students who have enough graded courses.
-- It uses a cursor to find eligible students and calls
-- the pr_recalculate_gpa procedure for each student.
-- It counts how many students had their GPA changed
-- and how many students kept the same GPA.
SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Students changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Students unchanged: ' || v_unchanged);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Students changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Students unchanged: ' || v_unchanged);
END;
/
--Procedure 3.2 – pr_course_report.
Code:
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name,
               instructor, department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY department, course_code;

    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id;

    v_graded NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_department_total NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('Department: ' ||
        NVL(p_department, 'All Departments'));

    FOR c IN c_courses LOOP

        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        FOR e IN c_enrollments(c.course_id) LOOP

            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + e.score;
            END IF;

           CASE e.grade
    WHEN 'A' THEN v_a := v_a + 1;
    WHEN 'B' THEN v_b := v_b + 1;
    WHEN 'C' THEN v_c := v_c + 1;
    WHEN 'D' THEN v_d := v_d + 1;
    WHEN 'F' THEN v_f := v_f + 1;
    ELSE NULL;
END CASE;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('-------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || c.course_code);
        DBMS_OUTPUT.PUT_LINE('Name: ' || c.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || c.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' ||
            fn_seats_left(c.course_id));
        DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Average score: ' ||
            NVL(TO_CHAR(v_average), 'No grades'));
        DBMS_OUTPUT.PUT_LINE(
            'Grades A/B/C/D/F: ' ||
            v_a || '/' || v_b || '/' || v_c || '/' ||
            v_d || '/' || v_f
        );

        v_department_total := v_department_total + v_graded;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Department total graded students: ' ||
        v_department_total
    );

END;
/

-- This procedure is created to display a report
-- about courses in a selected department or all
-- departments. It uses an outer cursor to get course
-- information and an inner cursor to get enrollment
-- scores and grades. It calculates the average score,
-- counts the different grades and displays the
-- available seats using fn_seats_left. At the end,
-- it displays the total number of graded students. 
SET SERVEROUTPUT ON;

BEGIN
    pr_course_report;
END;
/