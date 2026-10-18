-- ============================================================
-- ASSIGNMENT 3 solo work: CURSORS AND ADVANCED DATA PROCESSING
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 220;
SET PAGESIZE 100;

-- ===========================================
-- TASK A1: Students with an Average of 85 or Above
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- The grouped query keeps students with graded enrollments only.
-- RANK gives the same position to students with the same average.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS average_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS average_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY average_rank, full_name;

-- ===========================================
-- TASK A2: Course Demand Using PL/SQL Fundamentals
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- This intentionally uses one SELECT INTO for every course as requested.
DECLARE
    v_course_code  courses.course_code%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_fill_rate    NUMBER;
    v_label        VARCHAR2(20);
    v_low_count    PLS_INTEGER := 0;
    v_moderate_count PLS_INTEGER := 0;
    v_high_count   PLS_INTEGER := 0;
BEGIN
    FOR v_course_id IN 101..115 LOOP
        SELECT c.course_code,
               c.credits,
               c.max_students,
               (SELECT COUNT(*)
                  FROM enrollments e
                 WHERE e.course_id = c.course_id)
          INTO v_course_code, v_credits, v_max_students, v_enrolled
          FROM courses c
         WHERE c.course_id = v_course_id;

        v_fill_rate := ROUND((v_enrolled / NULLIF(v_max_students, 0)) * 100, 1);

        v_label := CASE
            WHEN v_fill_rate < 20 THEN 'Low Demand'
            WHEN v_fill_rate < 50 THEN 'Moderate Demand'
            ELSE 'High Demand'
        END;

        IF v_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_label = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled || '/' || v_max_students ||
            ' | Fill rate: ' || TO_CHAR(v_fill_rate, 'FM990.0') ||
            '% | ' || v_label);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Low Demand courses: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand courses: ' || v_high_count);
END;
/

-- ===========================================
-- TASK B1: Implicit Cursor Attributes After UPDATE
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
BEGIN
    UPDATE enrollments
       SET status = 'Completed'
     WHERE score IS NOT NULL
       AND course_id IN (
           SELECT course_id
             FROM courses
            WHERE department = 'Mathematics'
       );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
    -- COMMIT would have made the status changes permanent.
END;
/

-- ===========================================
-- TASK B2(a): DELETE for Student 1050 and Course 999
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- SQL%ISOPEN is always FALSE for an implicit cursor because Oracle
-- opens and closes it automatically when the SQL statement is executed.
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
    DELETE FROM enrollments
     WHERE student_id = v_student_id
       AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' ||
            v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
    ROLLBACK;
END;
/

-- ===========================================
-- TASK B2(b): DELETE for Student 1050 and Course 105
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 105;
BEGIN
    DELETE FROM enrollments
     WHERE student_id = v_student_id
       AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' ||
            v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
    ROLLBACK;
END;
/

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
DECLARE
    CURSOR cohort_cursor IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
          FROM students
         WHERE enrollment_date = DATE '2024-09-01'
         ORDER BY gpa DESC, student_id;

    v_student cohort_cursor%ROWTYPE;
    v_total   PLS_INTEGER := 0;
    v_gpa_sum NUMBER := 0;
BEGIN
    OPEN cohort_cursor;
    LOOP
        FETCH cohort_cursor INTO v_student;
        EXIT WHEN cohort_cursor%NOTFOUND;

        v_total := v_total + 1;
        v_gpa_sum := v_gpa_sum + NVL(v_student.gpa, 0);
        DBMS_OUTPUT.PUT_LINE(v_total || '. ' || v_student.full_name ||
            ' (' || v_student.student_id || ') | ' || v_student.email ||
            ' | GPA ' || TO_CHAR(v_student.gpa, 'FM0.0'));
    END LOOP;
    CLOSE cohort_cursor;

    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_total);
    IF v_total > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average GPA: ' ||
            TO_CHAR(ROUND(v_gpa_sum / v_total, 2), 'FM0.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average GPA: N/A');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF cohort_cursor%ISOPEN THEN
            CLOSE cohort_cursor;
        END IF;
        RAISE;
END;
/

-- ===========================================
-- TASK C2: Explicit Cursor Attributes
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
DECLARE
    CURSOR salary_cursor IS
        SELECT employee_id,
               first_name || ' ' || last_name AS full_name,
               salary
          FROM employees
         ORDER BY salary DESC, employee_id;
    v_employee salary_cursor%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before OPEN, cursor open: ' ||
        CASE WHEN salary_cursor%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
    OPEN salary_cursor;
    DBMS_OUTPUT.PUT_LINE('After OPEN, cursor open: ' ||
        CASE WHEN salary_cursor%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);

    LOOP
        FETCH salary_cursor INTO v_employee;
        EXIT WHEN salary_cursor%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(salary_cursor%ROWCOUNT || '. ' ||
            v_employee.full_name || ' (' || v_employee.employee_id ||
            ') | RWF ' || TO_CHAR(v_employee.salary, 'FM999,999,990.00'));
        EXIT WHEN salary_cursor%ROWCOUNT = 5;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Rows fetched: ' || salary_cursor%ROWCOUNT);
    -- This is 5, not the table total, because only five rows were fetched.
    CLOSE salary_cursor;
    DBMS_OUTPUT.PUT_LINE('After CLOSE, cursor open: ' ||
        CASE WHEN salary_cursor%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
EXCEPTION
    WHEN OTHERS THEN
        IF salary_cursor%ISOPEN THEN
            CLOSE salary_cursor;
        END IF;
        RAISE;
END;
/

-- ===========================================
-- TASK D1: Parameterized Cursor Course Rosters
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
DECLARE
    CURSOR roster_cursor(p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
          FROM enrollments e
          JOIN students s ON s.student_id = e.student_id
         WHERE e.course_id = p_course_id
         ORDER BY e.score DESC NULLS LAST, s.student_id;

    v_course_name courses.course_name%TYPE;
    v_total       PLS_INTEGER;
    v_graded      PLS_INTEGER;
    v_score_sum   NUMBER;

    PROCEDURE print_roster(p_course_id courses.course_id%TYPE) IS
    BEGIN
        SELECT course_name
          INTO v_course_name
          FROM courses
         WHERE course_id = p_course_id;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Course ' || p_course_id ||
            ': ' || v_course_name);
        v_total := 0;
        v_graded := 0;
        v_score_sum := 0;

        FOR student_rec IN roster_cursor(p_course_id) LOOP
            v_total := v_total + 1;
            IF student_rec.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(v_total || '. ' || student_rec.full_name ||
                    ' | Not graded');
            ELSE
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + student_rec.score;
                DBMS_OUTPUT.PUT_LINE(v_total || '. ' || student_rec.full_name ||
                    ' | Score: ' || student_rec.score ||
                    ' | Grade: ' || student_rec.grade);
            END IF;
        END LOOP;

        IF v_total = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Students: ' || v_total);
            DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
            IF v_graded > 0 THEN
                DBMS_OUTPUT.PUT_LINE('Average graded score: ' ||
                    TO_CHAR(ROUND(v_score_sum / v_graded, 2), 'FM990.00'));
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: N/A');
            END IF;
        END IF;
    END print_roster;
BEGIN
    print_roster(101);
    print_roster(103);
    print_roster(110);
END;
/

-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
DECLARE
    CURSOR staff_cursor(
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT employee_id,
               first_name || ' ' || last_name AS full_name,
               salary
          FROM employees
         WHERE department = p_department
           AND salary > p_min_salary
         ORDER BY salary DESC, employee_id;

    v_average       employees.salary%TYPE;
    v_staff_count   PLS_INTEGER;
    v_listed_here   PLS_INTEGER;
    v_total_listed  PLS_INTEGER := 0;
BEGIN
    FOR department_rec IN (
        SELECT department_name
          FROM departments
         ORDER BY department_name
    ) LOOP
        SELECT COUNT(*), NVL(AVG(salary), 0)
          INTO v_staff_count, v_average
          FROM employees
         WHERE department = department_rec.department_name;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || department_rec.department_name ||
            ' | Average salary: RWF ' ||
            TO_CHAR(v_average, 'FM999,999,990.00'));

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            v_listed_here := 0;
            FOR employee_rec IN staff_cursor(
                department_rec.department_name, v_average
            ) LOOP
                v_listed_here := v_listed_here + 1;
                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE(employee_rec.full_name ||
                    ' | Salary: RWF ' ||
                    TO_CHAR(employee_rec.salary, 'FM999,999,990.00') ||
                    ' | Above average by: RWF ' ||
                    TO_CHAR(employee_rec.salary - v_average,
                        'FM999,999,990.00'));
            END LOOP;
            IF v_listed_here = 0 THEN
                DBMS_OUTPUT.PUT_LINE('No staff above the department average');
            END IF;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Total employees listed: ' ||
        v_total_listed);
END;
/

-- ===========================================
-- TASK E1: SYS_REFCURSOR - Four Report Types
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- The procedure contains the common cursor logic and is called four times.
DECLARE
    PROCEDURE run_report(p_report VARCHAR2) IS
        v_cursor          SYS_REFCURSOR;
        v_student_id      students.student_id%TYPE;
        v_full_name       VARCHAR2(101);
        v_gpa             students.gpa%TYPE;
        v_enrollment_date students.enrollment_date%TYPE;
        v_report          VARCHAR2(20) := UPPER(p_report);
        v_opened          BOOLEAN := FALSE;
    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Report: ' || v_report);

        IF v_report = 'HONOURS' THEN
            OPEN v_cursor FOR
                SELECT student_id, first_name || ' ' || last_name,
                       gpa, enrollment_date
                  FROM students
                 WHERE gpa >= 3.7
                 ORDER BY gpa DESC, student_id;
            v_opened := TRUE;
        ELSIF v_report = 'PROBATION' THEN
            OPEN v_cursor FOR
                SELECT student_id, first_name || ' ' || last_name,
                       gpa, enrollment_date
                  FROM students
                 WHERE gpa < 3.0
                 ORDER BY gpa, student_id;
            v_opened := TRUE;
        ELSIF v_report = 'NEW_INTAKE' THEN
            OPEN v_cursor FOR
                SELECT student_id, first_name || ' ' || last_name,
                       gpa, enrollment_date
                  FROM students
                 WHERE enrollment_date >= DATE '2024-09-01'
                 ORDER BY enrollment_date DESC, student_id;
            v_opened := TRUE;
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unknown report type');
        END IF;

        IF v_opened THEN
            LOOP
                FETCH v_cursor
                 INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
                EXIT WHEN v_cursor%NOTFOUND;
                DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name ||
                    ' | GPA ' || TO_CHAR(v_gpa, 'FM0.00') || ' | ' ||
                    TO_CHAR(v_enrollment_date, 'DD-MON-YYYY'));
            END LOOP;
            DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
            CLOSE v_cursor;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF v_cursor%ISOPEN THEN
                CLOSE v_cursor;
            END IF;
            RAISE;
    END run_report;
BEGIN
    run_report('HONOURS');
    run_report('PROBATION');
    run_report('NEW_INTAKE');
    run_report('OTHER');
END;
/

-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- FOR UPDATE locks the selected rows against conflicting updates.
-- The locks are released by COMMIT or ROLLBACK; this block uses ROLLBACK.
DECLARE
    CURSOR curve_cursor IS
        SELECT student_id, score, grade
          FROM enrollments
         WHERE course_id = 101
           AND score IS NOT NULL
           AND score < 80
           FOR UPDATE OF score, grade;

    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count     PLS_INTEGER := 0;
BEGIN
    FOR enrollment_rec IN curve_cursor LOOP
        v_new_score := LEAST(enrollment_rec.score + 3, 100);
        v_new_grade := CASE
            WHEN v_new_score >= 90 THEN 'A'
            WHEN v_new_score >= 80 THEN 'B'
            WHEN v_new_score >= 70 THEN 'C'
            WHEN v_new_score >= 60 THEN 'D'
            ELSE 'F'
        END;

        UPDATE enrollments
           SET score = v_new_score,
               grade = v_new_grade
         WHERE CURRENT OF curve_cursor;

        v_count := v_count + 1;
        DBMS_OUTPUT.PUT_LINE('Student ' || enrollment_rec.student_id || ': ' ||
            enrollment_rec.score || ' (' || enrollment_rec.grade || ') -> ' ||
            v_new_score || ' (' || v_new_grade || ')');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
DECLARE
    CURSOR course_cursor IS
        SELECT course_id, course_code, course_name, instructor, max_students
          FROM courses
         WHERE department = 'Computer Science'
         ORDER BY course_code;

    CURSOR enrollment_cursor(p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score
          FROM enrollments e
          JOIN students s ON s.student_id = e.student_id
         WHERE e.course_id = p_course_id
         ORDER BY s.student_id;

    TYPE name_list_type IS TABLE OF VARCHAR2(101) INDEX BY PLS_INTEGER;
    TYPE score_list_type IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    v_names  name_list_type;
    v_scores score_list_type;

    v_course             course_cursor%ROWTYPE;
    v_enrolled           PLS_INTEGER;
    v_graded             PLS_INTEGER;
    v_score_sum          NUMBER;
    v_min_score          NUMBER;
    v_max_score          NUMBER;
    v_average            NUMBER;
    v_label              VARCHAR2(20);
    v_below_course       PLS_INTEGER;
    v_total_below        PLS_INTEGER := 0;
    v_courses_processed  PLS_INTEGER := 0;
    v_best_average       NUMBER := NULL;
    v_best_course        courses.course_code%TYPE := NULL;
BEGIN
    OPEN course_cursor;
    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;
        v_enrolled := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average := NULL;
        v_below_course := 0;
        v_names.DELETE;
        v_scores.DELETE;

        FOR enrollment_rec IN enrollment_cursor(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;
            IF enrollment_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_names(v_graded) := enrollment_rec.full_name;
                v_scores(v_graded) := enrollment_rec.score;
                v_score_sum := v_score_sum + enrollment_rec.score;

                IF v_min_score IS NULL OR enrollment_rec.score < v_min_score THEN
                    v_min_score := enrollment_rec.score;
                END IF;
                IF v_max_score IS NULL OR enrollment_rec.score > v_max_score THEN
                    v_max_score := enrollment_rec.score;
                END IF;
            END IF;
        END LOOP;

        IF v_graded = 0 THEN
            v_label := 'No results yet';
        ELSE
            v_average := v_score_sum / v_graded;
            v_label := CASE
                WHEN v_average >= 85 THEN 'Strong'
                WHEN v_average >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;

            IF v_best_average IS NULL OR v_average > v_best_average THEN
                v_best_average := v_average;
                v_best_course := v_course.course_code;
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || v_course.course_code || ' - ' ||
            v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrollment: ' || v_enrolled || '/' ||
            v_course.max_students || ' | Graded: ' || v_graded);

        IF v_graded = 0 THEN
            DBMS_OUTPUT.PUT_LINE('Min/Max/Average: N/A | ' || v_label);
            DBMS_OUTPUT.PUT_LINE('Below-average students: None');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Min: ' || v_min_score ||
                ' | Max: ' || v_max_score ||
                ' | Average: ' || TO_CHAR(ROUND(v_average, 2), 'FM990.00') ||
                ' | ' || v_label);
            DBMS_OUTPUT.PUT_LINE('Below-average students:');
            FOR i IN 1..v_graded LOOP
                IF v_scores(i) < v_average THEN
                    v_below_course := v_below_course + 1;
                    v_total_below := v_total_below + 1;
                    DBMS_OUTPUT.PUT_LINE('  - ' || v_names(i) ||
                        ' (' || v_scores(i) || ')');
                END IF;
            END LOOP;
            IF v_below_course = 0 THEN
                DBMS_OUTPUT.PUT_LINE('  None');
            END IF;
        END IF;
    END LOOP;
    CLOSE course_cursor;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);
    IF v_best_course IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Course with highest average: N/A');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Course with highest average: ' ||
            v_best_course || ' (' ||
            TO_CHAR(ROUND(v_best_average, 2), 'FM990.00') || ')');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below);
EXCEPTION
    WHEN OTHERS THEN
        IF course_cursor%ISOPEN THEN
            CLOSE course_cursor;
        END IF;
        RAISE;
END;
/


