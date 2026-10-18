
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
SET SERVEROUTPUT ON;
-- ===========================================
-- TASK A1: SQL - Graded student performance
-- ===========================================
-- Plain SQL query: include students with at least one graded enrollment,
-- retain averages >= 85, rank by average score, and order by that rank.
WITH graded AS (
    SELECT s.student_id,
           s.first_name || ' ' || s.last_name AS full_name,
           COUNT(e.score) AS graded_courses,
           ROUND(AVG(e.score), 1) AS average_score,
           MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e ON e.student_id = s.student_id
    WHERE e.score IS NOT NULL
    GROUP BY s.student_id, s.first_name, s.last_name
    HAVING AVG(e.score) >= 85
)
SELECT full_name,
       graded_courses,
       average_score,
       highest_score,
       RANK() OVER (ORDER BY average_score DESC) AS score_rank
FROM graded
ORDER BY score_rank, full_name;


-- ===========================================
-- TASK A2: PL/SQL Fundamentals - one SELECT INTO per course
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    v_course_code  courses.course_code%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_fill_rate    NUMBER;
    v_demand       VARCHAR2(20);
    v_low_count    PLS_INTEGER := 0;
    v_moderate_count PLS_INTEGER := 0;
    v_high_count   PLS_INTEGER := 0;
BEGIN
    FOR course_no IN 101..115 LOOP
        SELECT course_code, credits, max_students
          INTO v_course_code, v_credits, v_max_students
          FROM courses
         WHERE course_id = course_no;

        SELECT COUNT(*)
          INTO v_enrolled
          FROM enrollments
         WHERE course_id = course_no;

        v_fill_rate := CASE
                         WHEN NVL(v_max_students, 0) = 0 THEN 0
                         ELSE ROUND(v_enrolled / v_max_students * 100, 1)
                       END;

        v_demand := CASE
                      WHEN v_fill_rate < 20 THEN 'Low Demand'
                      WHEN v_fill_rate < 50 THEN 'Moderate Demand'
                      ELSE 'High Demand'
                    END;

        IF v_demand = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled || ' | Fill rate: ' ||
            TO_CHAR(v_fill_rate, '990.0') || '% | ' || v_demand);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Low Demand courses: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand courses: ' || v_high_count);
END;
/

-- ===========================================
-- TASK B1: Implicit Cursor - SQL%FOUND and SQL%ROWCOUNT
-- Student: [Your Name] | ID: [Your ID]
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
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT ||
            ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    -- COMMIT would make these changes permanent; ROLLBACK restores the lab data.
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2a: Implicit Cursor - SQL%NOTFOUND (no matching enrollment)
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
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

    -- SQL%ISOPEN is always FALSE for an implicit SQL cursor because Oracle
    -- opens and closes it automatically for each SQL statement.
    ROLLBACK;
END;
/

-- ===========================================
-- TASK B2b: Implicit Cursor - SQL%NOTFOUND (matching enrollment)
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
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

    -- SQL%ISOPEN is always FALSE for an implicit SQL cursor because Oracle
    -- manages its open/close lifecycle automatically.
    ROLLBACK;
END;
/

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    CURSOR cohort_cursor IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
          FROM students
         WHERE enrollment_date = DATE '2024-09-01'
         ORDER BY gpa DESC;

    v_student cohort_cursor%ROWTYPE;
    v_count PLS_INTEGER := 0;
    v_gpa_total NUMBER := 0;
BEGIN
    OPEN cohort_cursor;
    LOOP
        FETCH cohort_cursor INTO v_student;
        EXIT WHEN cohort_cursor%NOTFOUND;

        v_count := v_count + 1;
        v_gpa_total := v_gpa_total + NVL(v_student.gpa, 0);
        DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_student.full_name ||
            ' (' || v_student.student_id || ') | ' || v_student.email ||
            ' | GPA ' || TO_CHAR(v_student.gpa, '990.0'));
    END LOOP;
    CLOSE cohort_cursor;

    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' ||
            TO_CHAR(ROUND(v_gpa_total / v_count, 2), '990.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cohort average GPA: N/A');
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
-- TASK C2: Cursor Attributes - top five earners
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    CURSOR employee_cursor IS
        SELECT employee_id, first_name, last_name, salary
          FROM employees
         ORDER BY salary DESC NULLS LAST, employee_id;

    v_employee employee_cursor%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Cursor open before OPEN: ' ||
        CASE WHEN employee_cursor%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);

    OPEN employee_cursor;
    DBMS_OUTPUT.PUT_LINE('Cursor open after OPEN: ' ||
        CASE WHEN employee_cursor%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);

    LOOP
        FETCH employee_cursor INTO v_employee;
        EXIT WHEN employee_cursor%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(employee_cursor%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' || v_employee.last_name ||
            ' | Salary: ' || TO_CHAR(v_employee.salary, 'FM9999990.00'));
        EXIT WHEN employee_cursor%ROWCOUNT >= 5;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Cursor %ROWCOUNT after loop: ' ||
        employee_cursor%ROWCOUNT);
    -- %ROWCOUNT is the number fetched so far (five here), not the total
    -- number of employees in the table, because the cursor was stopped early.
    CLOSE employee_cursor;
    DBMS_OUTPUT.PUT_LINE('Cursor open after CLOSE: ' ||
        CASE WHEN employee_cursor%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
EXCEPTION
    WHEN OTHERS THEN
        IF employee_cursor%ISOPEN THEN
            CLOSE employee_cursor;
        END IF;
        RAISE;
END;
/

-- ===========================================
-- TASK D1: Parameterized Cursor FOR Loop - Course Roster
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    CURSOR roster_cursor(p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
          FROM enrollments e
          JOIN students s ON s.student_id = e.student_id
         WHERE e.course_id = p_course_id
         ORDER BY e.score DESC NULLS LAST, s.last_name, s.first_name;

    v_course_name courses.course_name%TYPE;
    v_students PLS_INTEGER;
    v_graded PLS_INTEGER;
    v_score_total NUMBER;
BEGIN
    FOR c IN (SELECT course_id FROM courses WHERE course_id IN (101, 103, 110)
              ORDER BY course_id) LOOP
        SELECT course_name INTO v_course_name
          FROM courses WHERE course_id = c.course_id;

        DBMS_OUTPUT.PUT_LINE('=== ' || v_course_name || ' (Course ' ||
            c.course_id || ') ===');
        v_students := 0;
        v_graded := 0;
        v_score_total := 0;

        FOR r IN roster_cursor(c.course_id) LOOP
            v_students := v_students + 1;
            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_score_total := v_score_total + r.score;
            END IF;

            DBMS_OUTPUT.PUT_LINE(r.full_name || ' | Score: ' ||
                CASE WHEN r.score IS NULL THEN 'Not graded'
                     ELSE TO_CHAR(r.score, 'FM990.00') END ||
                ' | Grade: ' || NVL(r.grade, 'N/A'));
        END LOOP;

        IF v_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Number of students: ' || v_students);
            DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
            IF v_graded > 0 THEN
                DBMS_OUTPUT.PUT_LINE('Average graded score: ' ||
                    TO_CHAR(ROUND(v_score_total / v_graded, 2), 'FM990.00'));
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: N/A');
            END IF;
        END IF;
    END LOOP;
END;
/

-- ===========================================
-- TASK D2: Parameterized Cursor - Staff Above Department Average
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    CURSOR above_average_cursor(
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT employee_id, first_name, last_name, salary
          FROM employees
         WHERE department = p_department
           AND salary > p_min_salary
         ORDER BY salary DESC;

    v_average_salary NUMBER;
    v_staff_count PLS_INTEGER;
    v_total_listed PLS_INTEGER := 0;
BEGIN
    FOR d IN (SELECT department_name FROM departments ORDER BY department_name) LOOP
        SELECT AVG(salary), COUNT(*)
          INTO v_average_salary, v_staff_count
          FROM employees
         WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);
        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            FOR e IN above_average_cursor(d.department_name, v_average_salary) LOOP
                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE(e.first_name || ' ' || e.last_name ||
                    ' | Salary: ' || TO_CHAR(e.salary, 'FM9999990.00') ||
                    ' | Above average by: ' ||
                    TO_CHAR(ROUND(e.salary - v_average_salary, 2), 'FM9999990.00'));
            END LOOP;
        END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total_listed);
END;
/

-- ===========================================
-- TASK E1a: SYS_REFCURSOR - HONOURS report
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';
    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(200);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_count PLS_INTEGER := 0;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
              FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
              FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
              FROM students WHERE enrollment_date >= DATE '2024-09-01'
             ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name ||
                ' | GPA ' || TO_CHAR(v_gpa, '990.00') ||
                ' | Enrolled ' || TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/

-- ===========================================
-- TASK E1b: SYS_REFCURSOR - PROBATION report
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'PROBATION';
    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(200);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;
    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                TO_CHAR(v_gpa, '990.00') || ' | Enrolled ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/

-- ===========================================
-- TASK E1c: SYS_REFCURSOR - NEW_INTAKE report
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'NEW_INTAKE';
    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(200);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;
    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                TO_CHAR(v_gpa, '990.00') || ' | Enrolled ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/

-- ===========================================
-- TASK E1d: SYS_REFCURSOR - Unknown report type
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'UNKNOWN';
    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(200);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;
    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                TO_CHAR(v_gpa, '990.00') || ' | Enrolled ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/

-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF - Score Curve
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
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
    v_changed PLS_INTEGER := 0;
BEGIN
    FOR e IN curve_cursor LOOP
        v_new_score := LEAST(e.score + 3, 100);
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

        v_changed := v_changed + 1;
        DBMS_OUTPUT.PUT_LINE('Student ' || e.student_id || ': ' ||
            TO_CHAR(e.score, 'FM990.0') || ' (' || NVL(e.grade, 'N/A') ||
            ') -> ' || TO_CHAR(v_new_score, 'FM990.0') || ' (' ||
            v_new_grade || ')');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_changed);
    -- FOR UPDATE locks the selected rows against conflicting updates while
    -- processing; ROLLBACK releases the locks and discards these changes.
    -- COMMIT would make the score/grade changes permanent and release locks.
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK G1: Combined Challenge - Computer Science Performance Report
-- Student: Gatete jimmy | ID:29658
-- Student: Dukuze hubert tobi| ID:29673
-- ===========================================
DECLARE
    CURSOR cs_courses_cursor IS
        SELECT course_id, course_code, course_name, instructor, max_students
          FROM courses
         WHERE department = 'Computer Science'
         ORDER BY course_code;

    CURSOR enrollment_cursor(p_course_id courses.course_id%TYPE) IS
        SELECT s.student_id,
               s.first_name || ' ' || s.last_name AS full_name,
               e.score
          FROM enrollments e
          JOIN students s ON s.student_id = e.student_id
         WHERE e.course_id = p_course_id
         ORDER BY s.last_name, s.first_name;

    v_course cs_courses_cursor%ROWTYPE;
    v_enrolled PLS_INTEGER;
    v_graded PLS_INTEGER;
    v_score_sum NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_average NUMBER;
    v_label VARCHAR2(30);
    v_courses_processed PLS_INTEGER := 0;
    v_below_total PLS_INTEGER := 0;
    v_best_average NUMBER := -1;
    v_best_course VARCHAR2(100) := 'N/A';
    TYPE name_array IS TABLE OF VARCHAR2(200) INDEX BY PLS_INTEGER;
    TYPE score_array IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    v_names name_array;
    v_scores score_array;
    v_below_count PLS_INTEGER;
BEGIN
    OPEN cs_courses_cursor;
    LOOP
        FETCH cs_courses_cursor INTO v_course;
        EXIT WHEN cs_courses_cursor%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;
        v_enrolled := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average := NULL;
        v_below_count := 0;
        v_names.DELETE;
        v_scores.DELETE;

        -- First pass through this course's enrollment rows computes the figures.
        FOR e IN enrollment_cursor(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + e.score;
                IF v_min_score IS NULL OR e.score < v_min_score THEN
                    v_min_score := e.score;
                END IF;
                IF v_max_score IS NULL OR e.score > v_max_score THEN
                    v_max_score := e.score;
                END IF;
                v_names(v_graded) := e.full_name;
                v_scores(v_graded) := e.score;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('================================================');
        DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

        IF v_graded = 0 THEN
            v_label := 'No results yet';
            DBMS_OUTPUT.PUT_LINE('Minimum: N/A | Maximum: N/A | Average: N/A');
            DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);
        ELSE
            v_average := v_score_sum / v_graded;
            v_label := CASE
                         WHEN v_average >= 85 THEN 'Strong'
                         WHEN v_average >= 75 THEN 'Satisfactory'
                         ELSE 'Needs Attention'
                       END;

            DBMS_OUTPUT.PUT_LINE('Minimum: ' || TO_CHAR(v_min_score, 'FM990.00') ||
                ' | Maximum: ' || TO_CHAR(v_max_score, 'FM990.00') ||
                ' | Average: ' || TO_CHAR(ROUND(v_average, 2), 'FM990.00'));
            DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);

            IF v_average > v_best_average THEN
                v_best_average := v_average;
                v_best_course := v_course.course_code || ' - ' || v_course.course_name;
            END IF;

            FOR i IN 1..v_graded LOOP
                IF v_scores(i) < v_average THEN
                    DBMS_OUTPUT.PUT_LINE('Below average: ' || v_names(i) ||
                        ' (' || TO_CHAR(v_scores(i), 'FM990.00') || ')');
                    v_below_count := v_below_count + 1;
                    v_below_total := v_below_total + 1;
                END IF;
            END LOOP;
        END IF;
    END LOOP;
    CLOSE cs_courses_cursor;

    DBMS_OUTPUT.PUT_LINE('================ SUMMARY ================');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);
    IF v_best_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE('Highest average course: ' || v_best_course ||
            ' (' || TO_CHAR(ROUND(v_best_average, 2), 'FM990.00') || ')');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Highest average course: N/A (no graded scores)');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Total below-average students found: ' || v_below_total);
EXCEPTION
    WHEN OTHERS THEN
        IF cs_courses_cursor%ISOPEN THEN
            CLOSE cs_courses_cursor;
        END IF;
        RAISE;
END;
/
