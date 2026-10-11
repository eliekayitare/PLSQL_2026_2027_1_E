
-- ===========================================
-- TASK A1: Student Performance Report
-- ===========================================
SELECT
    student_id,
    full_name,
    graded_courses,
    ROUND(average_score, 1) AS average_score,
    highest_score,
    RANK() OVER (ORDER BY average_score DESC) AS performance_rank
FROM (
    SELECT
        s.student_id,
        s.first_name || ' ' || s.last_name AS full_name,
        COUNT(e.score) AS graded_courses,
        AVG(e.score) AS average_score,
        MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e
        ON s.student_id = e.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name
    HAVING AVG(e.score) >= 85
)
ORDER BY performance_rank, full_name;

-- ===========================================
-- TASK A2: Course Enrollment and Demand Report
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    -- Variables for course information
    v_course_code COURSES.COURSE_ID%TYPE;
    v_credits COURSES.CREDITS%TYPE;
    v_max_students COURSES.MAX_STUDENTS%TYPE;
    v_enrolled NUMBER;
    v_fill_rate NUMBER;
    v_demand VARCHAR2(20);

    -- Counters for each demand category
    v_low_count NUMBER := 0;
    v_moderate_count NUMBER := 0;
    v_high_count NUMBER := 0;

BEGIN
    -- Check each course from 101 to 115
    FOR i IN 101..115 LOOP

        -- Get course details
        SELECT COURSE_ID, CREDITS, MAX_STUDENTS
        INTO v_course_code, v_credits, v_max_students
        FROM COURSES
        WHERE COURSE_ID = i;

        -- Count students enrolled in the current course
        SELECT COUNT(*)
        INTO v_enrolled
        FROM ENROLLMENTS
        WHERE COURSE_ID = i;

        -- Calculate the fill rate as a percentage
        IF v_max_students > 0 THEN
            v_fill_rate := ROUND(
                (v_enrolled / v_max_students) * 100, 1
            );
        ELSE
            v_fill_rate := 0;
        END IF;

        -- Label the course according to its fill rate
        CASE
            WHEN v_fill_rate < 20 THEN
                v_demand := 'Low Demand';
            WHEN v_fill_rate < 50 THEN
                v_demand := 'Moderate Demand';
            ELSE
                v_demand := 'High Demand';
        END CASE;

        -- Count courses in each demand category
        IF v_demand = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        -- Display the course report
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || v_fill_rate || '%' ||
            ' | Demand: ' || v_demand
        );

    END LOOP;

    -- Display the final demand counts
    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);

END;
/


-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- ===========================================

SET SERVEROUTPUT ON;

BEGIN
    -- Update graded enrollments in Mathematics courses.
    UPDATE ENROLLMENTS
    SET STATUS = 'Completed'
    WHERE SCORE IS NOT NULL
      AND COURSE_ID IN (
          SELECT COURSE_ID
          FROM COURSES
          WHERE DEPARTMENT = 'Mathematics'
      );

    -- Report whether any enrollments were updated.
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    -- COMMIT would make the update permanent.
    -- ROLLBACK restores the original data.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_student_id ENROLLMENTS.STUDENT_ID%TYPE := 1050;
    v_course_id  ENROLLMENTS.COURSE_ID%TYPE := 999;
BEGIN
    -- Delete the enrollment matching both IDs.
    DELETE FROM ENROLLMENTS
    WHERE STUDENT_ID = v_student_id
      AND COURSE_ID = v_course_id;

    -- Check whether the DELETE found a matching row.
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' ||
            v_student_id || ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    -- COMMIT would make the deletion permanent.
    -- ROLLBACK restores the original data.
    ROLLBACK;
END;
/


-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    -- Retrieve students in the September 2024 cohort.
    CURSOR c_students IS
        SELECT
            student_id,
            first_name || ' ' || last_name AS full_name,
            email,
            gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    -- Record variable matching the cursor columns.
    v_student_rec c_students%ROWTYPE;

    v_counter NUMBER := 0;
    v_gpa_count NUMBER := 0;
    v_gpa_sum NUMBER := 0;

BEGIN
    -- Open the cursor to begin retrieving rows.
    OPEN c_students;

    LOOP
        -- Fetch one student at a time.
        FETCH c_students INTO v_student_rec;

        -- Exit when no more rows are available.
        EXIT WHEN c_students%NOTFOUND;

        v_counter := v_counter + 1;

        -- Include only non-NULL GPAs in the average.
        IF v_student_rec.gpa IS NOT NULL THEN
            v_gpa_sum := v_gpa_sum + v_student_rec.gpa;
            v_gpa_count := v_gpa_count + 1;
        END IF;

        -- Print the numbered student details.
        DBMS_OUTPUT.PUT_LINE(
            v_counter || '. ' ||
            v_student_rec.full_name || ' (' ||
            v_student_rec.student_id || ') | ' ||
            v_student_rec.email || ' | GPA ' ||
            NVL(TO_CHAR(v_student_rec.gpa, 'FM990.0'), 'N/A')
        );
    END LOOP;

    -- Close the cursor after processing all rows.
    CLOSE c_students;

    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_counter);

    -- Calculate the average from recorded GPAs.
    IF v_gpa_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Cohort Average GPA: ' ||
            TO_CHAR(ROUND(v_gpa_sum / v_gpa_count, 2), 'FM990.00')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: N/A');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        -- Close the cursor if an error occurs while it is open.
        IF c_students%ISOPEN THEN
            CLOSE c_students;
        END IF;

        RAISE;
END;
/

-- ===========================================
-- TASK C2: Explicit Cursor Attributes
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    -- Retrieve employees from highest to lowest salary.
    CURSOR c_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC;

    -- Store each fetched employee's information.
    v_employee c_employees%ROWTYPE;

BEGIN
    -- Check cursor state before opening.
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Before OPEN: Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Before OPEN: Cursor is closed');
    END IF;

    -- Open the cursor.
    OPEN c_employees;

    -- Check cursor state after opening.
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('After OPEN: Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('After OPEN: Cursor is closed');
    END IF;

    LOOP
        -- Fetch the next employee.
        FETCH c_employees INTO v_employee;

        -- Stop if there are no more employees.
        EXIT WHEN c_employees%NOTFOUND;

        -- Stop after printing the top five employees.
        -- %ROWCOUNT counts rows fetched by this cursor.
        EXIT WHEN c_employees%ROWCOUNT > 5;

        -- Use %ROWCOUNT to number each employee.
        DBMS_OUTPUT.PUT_LINE(
            c_employees%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name ||
            ' | Salary: ' || v_employee.salary
        );
    END LOOP;

    -- Print the number of rows fetched.
    DBMS_OUTPUT.PUT_LINE(
        'Cursor ROWCOUNT: ' || c_employees%ROWCOUNT
    );

    -- Close the cursor.
    CLOSE c_employees;

    -- Check cursor state after closing.
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('After CLOSE: Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('After CLOSE: Cursor is closed');
    END IF;

    -- %ROWCOUNT after this loop is not necessarily the total
    -- number of employees because the loop stops after five rows.

END;
/

-- ===========================================
-- TASK D1: Course Roster
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor that retrieves students enrolled in a given course.
    CURSOR c_roster(p_course_id COURSES.COURSE_ID%TYPE) IS
        SELECT
            s.first_name || ' ' || s.last_name AS full_name,
            e.score,
            e.grade
        FROM ENROLLMENTS e
        JOIN STUDENTS s
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_course_name COURSES.COURSE_NAME%TYPE;

    v_student_count NUMBER;
    v_graded_count NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

BEGIN
    -- Produce a roster for courses 101, 103 and 110.
    FOR i IN 1..3 LOOP

        -- Reset totals for each course.
        v_student_count := 0;
        v_graded_count := 0;
        v_total_score := 0;

        -- Retrieve the course name.
        SELECT course_name
        INTO v_course_name
        FROM COURSES
        WHERE course_id =
            CASE i
                WHEN 1 THEN 101
                WHEN 2 THEN 103
                WHEN 3 THEN 110
            END;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('================================');

        -- Process every student in this course.
        FOR r IN c_roster(
            CASE i
                WHEN 1 THEN 101
                WHEN 2 THEN 103
                WHEN 3 THEN 110
            END
        ) LOOP

            v_student_count := v_student_count + 1;

            IF r.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_total_score := v_total_score + r.score;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                r.full_name ||
                ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'N/A')
            );

        END LOOP;

        -- Display course totals.
        IF v_student_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Number of students: ' || v_student_count
            );

            DBMS_OUTPUT.PUT_LINE(
                'Number graded: ' || v_graded_count
            );

            IF v_graded_count > 0 THEN
                v_average_score := v_total_score / v_graded_count;

                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    ROUND(v_average_score, 2)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: N/A');
            END IF;
        END IF;

    END LOOP;
END;
/

-- ===========================================
-- TASK D2: Employees Above Department Average
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_departments IS
        SELECT department_name
        FROM departments
        ORDER BY department_name;

    CURSOR c_employees(
        p_department employees.department%TYPE,
        p_average_salary employees.salary%TYPE
    ) IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = p_department
          AND salary > p_average_salary
        ORDER BY salary DESC;

    v_average_salary employees.salary%TYPE;
    v_employee_count NUMBER := 0;
    v_department_count NUMBER;
BEGIN
    FOR d IN c_departments LOOP

        SELECT COUNT(*), AVG(salary)
        INTO v_department_count, v_average_salary
        FROM employees
        WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);
        DBMS_OUTPUT.PUT_LINE('================================');

        IF v_department_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');

        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Average salary: ' || ROUND(v_average_salary, 2)
            );

            DECLARE
                v_found NUMBER := 0;
            BEGIN
                FOR e IN c_employees(
                    d.department_name,
                    v_average_salary
                ) LOOP
                    v_found := v_found + 1;
                    v_employee_count := v_employee_count + 1;

                    DBMS_OUTPUT.PUT_LINE(
                        e.first_name || ' ' || e.last_name ||
                        ' | Salary: ' || e.salary ||
                        ' | Above average by: ' ||
                        ROUND(e.salary - v_average_salary, 2)
                    );
                END LOOP;

                IF v_found = 0 THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'No employees earn above the department average'
                    );
                END IF;
            END;
        END IF;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed: ' || v_employee_count
    );
END;
/

-- ===========================================
-- TASK E1: Student Reports Using SYS_REFCURSOR
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    v_report_type VARCHAR2(30) := 'HONOURS';
    v_cursor SYS_REFCURSOR;

    v_student_id STUDENTS.STUDENT_ID%TYPE;
    v_first_name STUDENTS.FIRST_NAME%TYPE;
    v_last_name STUDENTS.LAST_NAME%TYPE;
    v_gpa STUDENTS.GPA%TYPE;
    v_enrollment_date STUDENTS.ENROLLMENT_DATE%TYPE;

    v_count NUMBER := 0;
BEGIN
    IF v_report_type = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name, gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report_type = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name, gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report_type = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name, gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report_type IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report_type);
        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        LOOP
            FETCH v_cursor
            INTO v_student_id, v_first_name, v_last_name,
                 v_gpa, v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            v_count := v_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_count || '. ' ||
                v_first_name || ' ' || v_last_name ||
                ' | ID: ' || v_student_id ||
                ' | GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A') ||
                ' | Enrollment date: ' ||
                TO_CHAR(v_enrollment_date, 'DD-MON-YYYY')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total students: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/


-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_curved_enrollments IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count NUMBER := 0;

BEGIN
    FOR r_env IN c_curved_enrollments LOOP

        v_new_score := LEAST(r_env.score + 3, 100);

        IF v_new_score >= 90 THEN
            v_new_grade := 'A';
        ELSIF v_new_score >= 80 THEN
            v_new_grade := 'B';
        ELSIF v_new_score >= 70 THEN
            v_new_grade := 'C';
        ELSIF v_new_score >= 60 THEN
            v_new_grade := 'D';
        ELSE
            v_new_grade := 'F';
        END IF;

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_curved_enrollments;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r_env.student_id ||
            ': ' || r_env.score || ' (' || r_env.grade || ')' ||
            ' -> ' || v_new_score || ' (' || v_new_grade || ')'
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_count);

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back successfully.');

END;
/

-- ===========================================
-- TASK G1: Nested Cursors and Course Analysis
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_name, instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_id;

    CURSOR c_enrollments(p_course_id courses.course_id%TYPE) IS
        SELECT e.student_id, e.score,
               s.first_name, s.last_name
        FROM enrollments e
        JOIN students s ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.student_id;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;
    v_below_average NUMBER;
    v_course_count NUMBER := 0;
    v_below_total NUMBER := 0;
    v_highest_average NUMBER := NULL;
    v_highest_course VARCHAR2(100) := NULL;
BEGIN
    FOR c IN c_courses LOOP
        v_course_count := v_course_count + 1;
        v_enrolled := 0;
        v_graded := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_total_score := 0;
        v_below_average := 0;
        v_average := NULL;

        -- First pass: calculate statistics for this course
        FOR e IN c_enrollments(c.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + e.score;

                IF v_min_score IS NULL OR e.score < v_min_score THEN
                    v_min_score := e.score;
                END IF;

                IF v_max_score IS NULL OR e.score > v_max_score THEN
                    v_max_score := e.score;
                END IF;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := v_total_score / v_graded;
        END IF;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || c.course_name ||
            ' (ID: ' || c.course_id || ')'
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || c.instructor);
        DBMS_OUTPUT.PUT_LINE(
            'Enrollment: ' || v_enrolled || ' / ' ||
            NVL(TO_CHAR(c.max_students), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);

        IF v_graded = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No results yet');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Minimum score: ' || v_min_score);
            DBMS_OUTPUT.PUT_LINE('Maximum score: ' || v_max_score);
            DBMS_OUTPUT.PUT_LINE('Average score: ' || ROUND(v_average, 2));

            IF v_average >= 85 THEN
                DBMS_OUTPUT.PUT_LINE('Performance: Strong');
            ELSIF v_average >= 75 THEN
                DBMS_OUTPUT.PUT_LINE('Performance: Satisfactory');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Performance: Needs Attention');
            END IF;

            IF v_highest_average IS NULL
               OR v_average > v_highest_average THEN
                v_highest_average := v_average;
                v_highest_course := c.course_name;
            END IF;

            DBMS_OUTPUT.PUT_LINE('Students below course average:');

            -- Second pass: identify below-average students
            FOR e IN c_enrollments(c.course_id) LOOP
                IF e.score IS NOT NULL AND e.score < v_average THEN
                    DBMS_OUTPUT.PUT_LINE(
                        e.first_name || ' ' || e.last_name ||
                        ' | Score: ' || e.score
                    );

                    v_below_average := v_below_average + 1;
                    v_below_total := v_below_total + 1;
                END IF;
            END LOOP;

            IF v_below_average = 0 THEN
                DBMS_OUTPUT.PUT_LINE('None');
            END IF;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('FINAL SUMMARY');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_course_count);

    IF v_highest_course IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average: ' || v_highest_course ||
            ' (' || ROUND(v_highest_average, 2) || ')'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No graded course results available.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total students below course averages: ' || v_below_total
    );
END;
/