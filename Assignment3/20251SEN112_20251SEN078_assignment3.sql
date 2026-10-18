SET SERVEROUTPUT ON;
SECTION A;
-- =================================================================================
-- TASK A1: SQL Ranking of Students
-- Student: [costah kayitesi, NIYONKURU Aime Theotime]  ID: [20251SEN112,20251SEN078]
-- ==================================================================================
-- Select students who have graded enrollments.
-- Calculate the number of graded courses, average score,
-- and highest score. Keep averages of at least 85,
-- rank students using RANK(), and order by rank.

SELECT full_name,graded_courses,average_score,highest_score,
       RANK() OVER (ORDER BY average_score DESC) AS student_rank
FROM (
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           COUNT(e.score) AS graded_courses,
           ROUND(AVG(e.score), 1) AS average_score,
           MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e
      ON e.student_id = s.student_id
    WHERE e.score IS NOT NULL
    GROUP BY s.student_id, s.first_name, s.last_name
    HAVING AVG(e.score) >= 85)
ORDER BY student_rank;


-- ==================================================================================
-- TASK A2: PL/SQL Fundamentals Without Cursors
-- Student: [costah kayitesi, NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ===================================================================================
-- Use a numeric FOR loop over course IDs 101 to 115.
-- SELECT INTO retrieves each course's information and enrollment count.
-- CASE labels demand, and IF statements count each demand category.

SET SERVEROUTPUT ON;
DECLARE
    v_course_code   courses.course_code%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      NUMBER;
    v_fill_rate     NUMBER;
    v_label         VARCHAR2(30);
    v_low           NUMBER := 0;
    v_moderate      NUMBER := 0;
    v_high          NUMBER := 0;
BEGIN
    FOR i IN 101..115 LOOP
        BEGIN
            SELECT course_code, credits, max_students
            INTO v_course_code, v_credits, v_max_students
            FROM courses
            WHERE course_id = i;

            SELECT COUNT(*)
            INTO v_enrolled
            FROM enrollments
            WHERE course_id = i;

            IF NVL(v_max_students, 0) > 0 THEN
                v_fill_rate := ROUND(v_enrolled / v_max_students * 100, 1);
            ELSE
                v_fill_rate := 0;
            END IF;

            CASE
                WHEN v_fill_rate < 20 THEN v_label := 'Low Demand';
                WHEN v_fill_rate < 50 THEN v_label := 'Moderate Demand';
                ELSE v_label := 'High Demand';
            END CASE;

            IF v_label = 'Low Demand' THEN
                v_low := v_low + 1;
            ELSIF v_label = 'Moderate Demand' THEN
                v_moderate := v_moderate + 1;
            ELSE
                v_high := v_high + 1;
            END IF;

            DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
                ' | Enrolled: ' || v_enrolled || ' | Fill rate: ' || v_fill_rate ||
                '% | ' || v_label);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Course ID ' || i || ' not found');
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high);
END;
/


SECTION B
-- ==================================================================================
-- TASK B1: IMPLICIT CURSORS WITH SQL%FOUND and SQL%ROWCOUNT
-- Student: [costah kayitesi, NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ===================================================================================
-- Update all graded enrollments in Mathematics courses with one UPDATE statement. SQL%FOUND indicates whether
-- any rows were updated; SQL%ROWCOUNT gives the row count.
-- ROLLBACK restores the original data. 
SET SERVEROUTPUT ON;
BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE LOWER(department) = 'mathematics' );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/


-- ==================================================================================
-- TASK B2: SQL%NOTFOUND
-- Student: [costah kayitesi, NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ==================================================================================
-- Delete an enrollment matching both IDs.
-- SQL%NOTFOUND is TRUE when the DELETE affects no rows.
-- ROLLBACK preserves the original database.
-- SQL%ISOPEN is always FALSE for an implicit SQL cursor because Oracle automatically manages its open and close.
SET SERVEROUTPUT ON;
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/

SECTION C
-- ===================================================================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: [costah kayitesi, NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ===================================================================================
-- Declare an explicit cursor for the 2024-09-01 cohort.
-- Use %ROWTYPE to receive fetched rows.
-- Calculate the total students and average GPA inside the loop.
-- CLOSE the cursor normally and close it in the exception handler
-- Exit when no data found
SET SERVEROUTPUT ON;
DECLARE
    CURSOR cursor_students IS
        SELECT student_id,first_name, last_name AS full_name,email,gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC NULLS LAST;

    v_student cursor_students%ROWTYPE;
    v_total NUMBER := 0;
    v_gpa_count NUMBER := 0;
    v_gpa_sum NUMBER := 0;
BEGIN
    OPEN cursor_students;

    LOOP
        FETCH cursor_students INTO v_student;
        EXIT WHEN cursor_students%NOTFOUND;

        v_total := v_total + 1;

        IF v_student.gpa IS NOT NULL THEN
            v_gpa_sum := v_gpa_sum + v_student.gpa;
            v_gpa_count := v_gpa_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(v_total || '. ' || v_student.full_name ||' (' || v_student.student_id || ') | ' ||v_student.email || ' | GPA ' ||
            NVL(TO_CHAR(v_student.gpa, 'FM990.0'), 'N/A'));
    END LOOP;

    CLOSE cursor_students;

    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_total);

    IF v_gpa_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' || ROUND(v_gpa_sum / v_gpa_count, 2) );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cohort average GPA: N/A');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF cursor_students%ISOPEN THEN
            CLOSE cursor_students;
        END IF;
END;
/


-- ==================================================================================
-- TASK C2: Explicit Cursor Attributes
-- Student: [costah kayitesi, NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ===================================================================================
-- Use %ISOPEN before opening, after opening, and after closing.
-- Use %ROWCOUNT to number the employees and stop after five.
-- %ROWCOUNT counts rows fetched by this cursor, not all employees
-- in the table. The cursor is closed even if an error occurs.
SET SERVEROUTPUT ON;
DECLARE
    CURSOR cursor_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC NULLS LAST, employee_id;

    v_employee cursor_employees%ROWTYPE;
BEGIN
    IF cursor_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor state before OPEN: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor state before OPEN: CLOSED');
    END IF;

    OPEN cursor_employees;

    IF cursor_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor state after OPEN: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor state after OPEN: CLOSED');
    END IF;

    LOOP
        FETCH cursor_employees INTO v_employee;
        EXIT WHEN cursor_employees%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(cursor_employees%ROWCOUNT || '. ' ||v_employee.first_name || ' ' ||v_employee.last_name ||' | Salary: ' || v_employee.salary);

        EXIT WHEN cursor_employees%ROWCOUNT = 5;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Cursor row count: ' || cursor_employees%ROWCOUNT);

    CLOSE cursor_employees;

    IF cursor_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor state after CLOSE: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor state after CLOSE: CLOSED');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF cursor_employees%ISOPEN THEN
            CLOSE cursor_employees;
        END IF;
END;
/

SECTION D
-- ==================================================================================
-- TASK D1: Course Roster with Parameterized Cursor
-- Student: [costah kayitesi, NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ===================================================================================
-- The parameterized cursor returns each student's name, score, and grade for a specified course.
-- The cursor FOR loop automatically opens and closes the cursor.
-- Calculate the enrollment count, graded count, and average using values processed inside the loop.
SET SERVEROUTPUT ON;
DECLARE
    CURSOR cursor_roster(p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,e.score,e.grade
        FROM enrollments e
        JOIN students s
          ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST, s.student_id;

    v_course_name courses.course_name%TYPE;
    v_total NUMBER;
    v_graded NUMBER;
    v_score_sum NUMBER;
    v_average NUMBER;

    PROCEDURE print_roster(p_course_id NUMBER) IS
    BEGIN
        SELECT course_name
        INTO v_course_name
        FROM courses
        WHERE course_id = p_course_id;

        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
        v_total := 0;
        v_graded := 0;
        v_score_sum := 0;

        FOR r IN cursor_roster(p_course_id) LOOP
            v_total := v_total + 1;

            IF r.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(r.full_name || ' | Not graded' );
            ELSE
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + r.score;

                DBMS_OUTPUT.PUT_LINE( r.full_name || ' | Score: ' || r.score ||' | Grade: ' || NVL(r.grade, 'N/A'));
            END IF;
        END LOOP;

        IF v_total = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Number of students: ' || v_total);
            DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

            IF v_graded > 0 THEN
                v_average := v_score_sum / v_graded;
                DBMS_OUTPUT.PUT_LINE( 'Average graded score: ' || ROUND(v_average, 2) );
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: N/A');
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE( 'Course ID ' || p_course_id || ' not found');
    END print_roster;

BEGIN
    print_roster(101);
    print_roster(103);
    print_roster(110);
END;
/


-- ==================================================================================
-- TASK D2: Staff Above Department Average
-- Student: [costah kayitesi,NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ===================================================================================
-- Use a cursor FOR loop over departments.
-- Calculate each department's average salary, then use a parameterized cursor FOR loop to list employees earning more.
-- Count all employees listed across all departments.

SET SERVEROUTPUT ON;
DECLARE
    CURSOR cursor_departments IS
        SELECT department_id, department_name
        FROM departments
        ORDER BY department_id;

    cursor_emp             SYS_REFCURSOR;
    v_col             VARCHAR2(128);
    v_first           employees.first_name%TYPE;
    v_last            employees.last_name%TYPE;
    v_salary          employees.salary%TYPE;
    v_staff_count     NUMBER;
    v_average_salary  NUMBER;
    v_total_listed    NUMBER := 0;
BEGIN
    BEGIN
        SELECT column_name
        INTO v_col
        FROM user_tab_columns
        WHERE table_name = 'EMPLOYEES'
          AND column_name IN ('DEPARTMENT_ID','DEPT_ID','DEPARTMENT','DEPT',
                              'DEPT_NO','DEPARTMENT_NO','DEPTNO','DEP_ID',
                              'DEPT_CODE','DEPARTMENT_CODE')
          AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('No department column found in EMPLOYEES.');
            FOR c IN (SELECT column_name 
            FROM user_tab_columns
            WHERE table_name = 'EMPLOYEES'
            ORDER BY column_id) LOOP
                DBMS_OUTPUT.PUT_LINE(' - ' || c.column_name);
            END LOOP;
            RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE('Using column: ' || v_col);

    FOR d IN cursor_departments LOOP
        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);

        EXECUTE IMMEDIATE
            'SELECT COUNT(*), AVG(salary)
            FROM employees
            WHERE ' || v_col || ' = :1'
            INTO v_staff_count, v_average_salary
            USING d.department_id;

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            OPEN cursor_emp FOR
                'SELECT first_name, last_name, salary 
                FROM employees
                WHERE '|| v_col || ' = :1 AND salary > :2 
                ORDER BY salary DESC'
                USING d.department_id, v_average_salary;

            LOOP
                FETCH cursor_emp INTO v_first, v_last, v_salary;
                EXIT WHEN cursor_emp%NOTFOUND;

                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE( v_first || ' ' || v_last || ' | Salary: ' || v_salary ||
                    ' | Above average by: ' || ROUND(v_salary - v_average_salary, 0)  );
            END LOOP;

            CLOSE cursor_emp;
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total_listed);

EXCEPTION
    WHEN OTHERS THEN
        IF cursor_emp%ISOPEN THEN
            CLOSE cursor_emp;
        END IF;
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/


SECTION E
-- ==================================================================================
-- TASK E1: One Cursor, Three Reports
-- Student: [costah kayitesi,NIYONKURU Aime Theotime ] | ID: [20251SEN112,20251SEN078]
-- ===================================================================================
-- Use SYS_REFCURSOR to execute one of three queries.
-- All queries return the same four columns.
-- A common FETCH loop prints the selected report.
-- The invalid report type does not open the cursor.
SET SERVEROUTPUT ON;
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(30);

    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(200);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
BEGIN
    v_report := 'HONOURS';

    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id,first_name,last_name AS full_name,gpa,enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id,first_name,last_name AS full_name,gpa,enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id,first_name,last_name AS full_name,gpa,enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        LOOP
            FETCH v_cursor
            INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name ||' | GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A') ||
                ' | Enrollment date: ' || TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));
        END LOOP;

        DBMS_OUTPUT.PUT_LINE( 'Rows returned: ' || v_cursor%ROWCOUNT );

        CLOSE v_cursor;
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF v_cursor%ISOPEN THEN
            CLOSE v_cursor;
        END IF;
END;
/
SECTION F

-- ==================================================================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF
-- Student: [costah kayitesi,NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ==================================================================================
-- FOR UPDATE locks the selected rows so other transactions
-- cannot modify them incompatibly while the cursor is used.
-- The locks are released by  ROLLBACK.
-- WHERE CURRENT OF updates the row currently fetched.
-- ROLLBACK restores the original scores and grades.
SET SERVEROUTPUT ON;
DECLARE
    CURSOR cursor_curve IS
        SELECT student_id, course_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count NUMBER := 0;
BEGIN
    FOR r IN cursor_curve LOOP
        v_new_score := LEAST(r.score + 3, 100);

        v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF cursor_curve;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE( 'Student ' || r.student_id || ': ' || r.score || ' (' || r.grade || ') -> ' ||
            v_new_score || ' (' || v_new_grade || ')'  );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE( 'Total enrollments curved: ' || v_count );

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
       
END;
/

SECTION G
-- ==================================================================================
-- TASK G1: Computer Science Course Performance Report
-- Student: [costah kayitesi,NIYONKURU Aime Theotime] | ID: [20251SEN112,20251SEN078]
-- ==================================================================================
-- The outer explicit cursor uses OPEN, FETCH, and CLOSE.
-- The inner parameterized cursor uses a cursor FOR loop.
-- Calculate enrollment totals, graded totals, minimum,
-- maximum, average, and below-average student names in loops.
SET SERVEROUTPUT ON; 
DECLARE
    CURSOR cursor_courses IS
        SELECT course_id,course_code,course_name,instructor,max_students
        FROM courses
        WHERE LOWER(TRIM(department)) = 'computer science'
        ORDER BY course_code;

    CURSOR cursor_enrollments(p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name,s.last_name AS full_name,e.score
        FROM enrollments e
        JOIN students s
          ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY s.student_id;

    v_course cursor_courses%ROWTYPE;

    TYPE t_names IS TABLE OF VARCHAR2(200)
        INDEX BY PLS_INTEGER;
    TYPE t_scores IS TABLE OF NUMBER
        INDEX BY PLS_INTEGER;

    v_names t_names;
    v_scores t_scores;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_score_sum NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_average NUMBER;
    v_below_count NUMBER := 0;
    v_course_count NUMBER := 0;

    v_best_average NUMBER := -1;
    v_best_course VARCHAR2(100) := 'N/A';

    v_index PLS_INTEGER;
    v_below_this_course NUMBER;
    v_label VARCHAR2(30);
BEGIN
    OPEN cursor_courses;

    LOOP
        FETCH cursor_courses INTO v_course;
        EXIT WHEN cursor_courses%NOTFOUND;

        v_course_count := v_course_count + 1;
        v_enrolled := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_below_this_course := 0;

        v_names.DELETE;
        v_scores.DELETE;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE( 'Course: ' || v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor );

        FOR r IN cursor_enrollments(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + r.score;

                IF v_min_score IS NULL OR r.score < v_min_score THEN
                    v_min_score := r.score;
                END IF;

                IF v_max_score IS NULL OR r.score > v_max_score THEN
                    v_max_score := r.score;
                END IF;

                v_names(v_graded) := r.full_name;
                v_scores(v_graded) := r.score;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE( 'Enrolled: ' || v_enrolled || ' / ' || NVL(TO_CHAR(v_course.max_students), 'N/A') );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

        IF v_graded = 0 THEN
            v_average := NULL;
            v_label := 'No results yet';

            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        ELSE
            v_average := v_score_sum / v_graded;

            v_label :=
                CASE
                    WHEN v_average >= 85 THEN 'Strong'
                    WHEN v_average >= 75 THEN 'Satisfactory'
                    ELSE 'Needs Attention'
                END;

            DBMS_OUTPUT.PUT_LINE( 'Minimum score: ' || v_min_score );
            DBMS_OUTPUT.PUT_LINE( 'Maximum score: ' || v_max_score   );
            DBMS_OUTPUT.PUT_LINE( 'Average score: ' || ROUND(v_average, 0)   );

            IF v_average > v_best_average THEN
                v_best_average := v_average;
                v_best_course := v_course.course_code;
            END IF;

            FOR i IN 1..v_graded LOOP
                IF v_scores(i) < v_average THEN
                    v_below_count := v_below_count + 1;
                    v_below_this_course := v_below_this_course + 1;

                    DBMS_OUTPUT.PUT_LINE( 'Below-average student: ' || v_names(i) ||  ' | Score: ' || v_scores(i)  );
                END IF;
            END LOOP;

            IF v_below_this_course = 0 THEN
                DBMS_OUTPUT.PUT_LINE('No students scored below the course average'    );
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Performance label: ' || v_label);
    END LOOP;

    CLOSE cursor_courses;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('SUMMARY');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_course_count);

    IF v_best_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE( 'Course with highest average: ' || v_best_course || ' | Average: ' || ROUND(v_best_average,0)  );
    ELSE
        DBMS_OUTPUT.PUT_LINE( 'Course with highest average: No graded results' );
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total below-average students found: ' || v_below_count  );

EXCEPTION
    WHEN OTHERS THEN
        IF cursor_courses%ISOPEN THEN
            CLOSE cursor_courses;
        END IF;
END;
/
COMMIT;