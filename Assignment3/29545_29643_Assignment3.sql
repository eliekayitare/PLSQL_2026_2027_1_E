 SET SERVEROUTPUT ON
-- ===========================================
-- TASK A1:Fetches ranked names, graded course counts, averages, and max scores for students with an average score of 85 or higher.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================
SELECT
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS student_rank
FROM STUDENTS s
JOIN ENROLLMENTS e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
HAVING AVG(e.score) >= 85
ORDER BY student_rank; 


-- ===========================================
-- TASK A2:Iterates across course IDs 101 to 115 to evaluate seating capacity, print fill percentage metrics,
-- assign a demand classification, and tally total courses per category.
-- Student: [SHEMA CEDRIC ] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    v_course_code COURSES.course_code%TYPE;
    v_credits     COURSES.credits%TYPE;
    v_max_students COURSES.max_students%TYPE;
    v_enrolled    NUMBER;
    v_fill_rate   NUMBER;
    v_demand      VARCHAR2(20);
    v_low_count       NUMBER := 0;
    v_moderate_count  NUMBER := 0;
    v_high_count      NUMBER := 0;

BEGIN
    FOR v_course_id IN 101..115 LOOP

        SELECT course_code, credits, max_students
        INTO v_course_code, v_credits, v_max_students
        FROM COURSES
        WHERE course_id = v_course_id;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM ENROLLMENTS
        WHERE course_id = v_course_id;

        IF v_max_students > 0 THEN
            v_fill_rate := ROUND(
                (v_enrolled / v_max_students) * 100, 1
            );
        ELSE
            v_fill_rate := 0;
        END IF;

        v_demand :=
            CASE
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

        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || TO_CHAR(v_fill_rate, 'FM990.0') || '%' ||
            ' | Demand: ' || v_demand
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== DEMAND SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);

END;
/


-- ===========================================
-- TASK B1:Marks graded Mathematics course enrollments as 'Completed', uses implicit cursor attributes
-- to output the affected row count, and reverts all updates via rollback.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
BEGIN
    UPDATE ENROLLMENTS
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM COURSES
          WHERE department = 'Mathematics'
      );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/


-- ===========================================
-- TASK B2:This block deletes an enrollment matching a student and course, reports whether a row was deleted,
-- and rolls back the change; SQL%ISOPEN is always FALSE because an implicit SQL cursor closes automatically after its SQL statement finishes executing.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | [29643]

DECLARE
    v_student_id ENROLLMENTS.student_id%TYPE := 1050;
    v_course_id  ENROLLMENTS.course_id%TYPE := 999;
BEGIN
    DELETE FROM ENROLLMENTS
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' || v_student_id ||
            ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/

DECLARE
    v_student_id ENROLLMENTS.student_id%TYPE := 1050;
    v_course_id  ENROLLMENTS.course_id%TYPE := 105;
BEGIN
    DELETE FROM ENROLLMENTS
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' || v_student_id ||
            ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/


-- ===========================================
-- TASK C1:Opens an explicit cursor to query students enrolled on 2024-09-01, iterates through their records to display details sorted by GPA descending, computes the running average GPA, and closes the cursor upon completion.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    CURSOR student_cursor IS
        SELECT
            student_id,
            first_name || ' ' || last_name AS full_name,
            email,
            gpa
        FROM STUDENTS
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_student student_cursor%ROWTYPE;

    v_count NUMBER := 0;
    v_total_gpa NUMBER := 0;
    v_average_gpa NUMBER := 0;

BEGIN
    OPEN student_cursor;

    LOOP
        FETCH student_cursor INTO v_student;
        EXIT WHEN student_cursor%NOTFOUND;

        v_count := v_count + 1;
        v_total_gpa := v_total_gpa + v_student.gpa;

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ' ||
            v_student.full_name || ' (' ||
            v_student.student_id || ') | ' ||
            v_student.email || ' | GPA ' ||
            TO_CHAR(v_student.gpa, 'FM990.0')
        );
    END LOOP;

    CLOSE student_cursor;

    IF v_count > 0 THEN
        v_average_gpa := v_total_gpa / v_count;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
    
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Average GPA: ' || TO_CHAR(ROUND(v_average_gpa, 2), 'FM990.00')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average GPA: No students found');
    END IF;

END;
/


-- ===========================================
-- TASK C2: This PL/SQL block displays cursor states using %ISOPEN and prints the top five highest-paid employees using %ROWCOUNT. 
-- After the loop, %ROWCOUNT is not the total number of employees because only five rows are fetched from the cursor.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    CURSOR employee_cursor IS
        SELECT employee_id, salary
        FROM EMPLOYEES
        ORDER BY salary DESC;

    v_employee employee_cursor%ROWTYPE;

BEGIN
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Before opening: Cursor is OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Before opening: Cursor is CLOSED');
    END IF;

    OPEN employee_cursor;

    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('After opening: Cursor is OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('After opening: Cursor is CLOSED');
    END IF;

    LOOP
        FETCH employee_cursor INTO v_employee;

        EXIT WHEN employee_cursor%NOTFOUND OR employee_cursor%ROWCOUNT > 5;

        DBMS_OUTPUT.PUT_LINE(
            employee_cursor%ROWCOUNT || '. ' ||
            ' | ID: ' || v_employee.employee_id ||
            ' | Salary: ' || v_employee.salary
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || employee_cursor%ROWCOUNT
    );

    CLOSE employee_cursor;

    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('After closing: Cursor is OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('After closing: Cursor is CLOSED');
    END IF;

END;
/


-- ===========================================
-- TASK D1: This PL/SQL block uses a parameterized cursor and a cursor FOR loop to print  student rosters for courses 101, 103, and 110, 
-- showing grading information and course statistics, or a message when no students are enrolled.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    CURSOR course_roster(p_course_id COURSES.course_id%TYPE) IS
        SELECT
            s.first_name || ' ' || s.last_name AS full_name,
            e.score,
            e.grade
        FROM ENROLLMENTS e
        JOIN STUDENTS s
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_course_name COURSES.course_name%TYPE;
    v_total_students NUMBER;
    v_graded_students NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

BEGIN
    FOR c IN 101..1 LOOP
        NULL;
    END LOOP;

    FOR c IN (
        SELECT course_id, course_name
        FROM COURSES
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('===== ' || c.course_name || ' =====');

        v_total_students := 0;
        v_graded_students := 0;
        v_total_score := 0;

        FOR student IN course_roster(c.course_id) LOOP
            v_total_students := v_total_students + 1;

            IF student.score IS NOT NULL THEN
                v_graded_students := v_graded_students + 1;
                v_total_score := v_total_score + student.score;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                student.full_name || ' | Score: ' ||
                CASE
                    WHEN student.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(student.score)
                END ||
                ' | Grade: ' ||
                NVL(student.grade, 'Not graded')
            );
        END LOOP;

        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Number of students: ' || v_total_students);
            DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded_students);

            IF v_graded_students > 0 THEN
                v_average_score := ROUND(
                    v_total_score / v_graded_students, 1
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' || v_average_score
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: No graded scores');
            END IF;
        END IF;

    END LOOP;
END;
/


-- ===========================================
-- TASK D2:Traverses each department to compute its average salary, retrieves above-average earners via a parameterized cursor, accounts for empty departments, and tracks total employees listed.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    CURSOR high_salary_cursor(
        p_department EMPLOYEES.department%TYPE,
        p_min_salary EMPLOYEES.salary%TYPE
    ) IS
        SELECT employee_id, salary
        FROM EMPLOYEES
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_average_salary NUMBER;
    v_staff_count NUMBER;
    v_department_employees NUMBER;
    v_total_listed NUMBER := 0;

BEGIN
    FOR d IN (
        SELECT department_name
        FROM DEPARTMENTS
        ORDER BY department_name
    ) LOOP

        SELECT AVG(salary), COUNT(*)
        INTO v_average_salary, v_staff_count
        FROM EMPLOYEES
        WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Department: ' || d.department_name);

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Average salary: ' || ROUND(v_average_salary, 2)
            );

            v_department_employees := 0;

            FOR e IN high_salary_cursor(
                d.department_name,
                v_average_salary
            ) LOOP
                v_department_employees := v_department_employees + 1;
                v_total_listed := v_total_listed + 1;

                DBMS_OUTPUT.PUT_LINE(
                    'Employee: ' ||
                    ' | ID: ' || e.employee_id ||
                    ' | Salary: ' || TO_CHAR(e.salary, 'FM999999990.00') ||
                    ' | Above average by: ' ||
                    TO_CHAR(
                        ROUND(e.salary - v_average_salary, 2),
                        'FM999999990.00'
                    )
                );
            END LOOP;

            IF v_department_employees = 0 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'No employees earn above the department average'
                );
            END IF;
        END IF;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed: ' || v_total_listed
    );

END;
/

-- ===========================================
-- TASK E1: This PL/SQL block uses one SYS_REFCURSOR to generate HONOURS, PROBATION, or NEW_INTAKE reports, fetches and prints 
-- results through one common loop, displays the cursor row count, and handles unknown report types without opening it.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';
    v_student_id STUDENTS.student_id%TYPE;
    v_full_name VARCHAR2(200);
    v_gpa STUDENTS.gpa%TYPE;
    v_enrollment_date STUDENTS.enrollment_date%TYPE;
    v_row_count NUMBER := 0;

BEGIN
    IF v_report = 'HONOURS' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM STUDENTS
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM STUDENTS
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM STUDENTS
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

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' ||
                v_full_name || ' | GPA ' ||
                TO_CHAR(v_gpa, 'FM990.00') || ' | ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);

        CLOSE v_cursor;
    END IF;

END;
/

-- ===========================================
-- TASK F1: This PL/SQL block applies a three-point curve to graded enrollments in course 101, caps scores at 100, recalculates letter grades, 
-- and updates rows using WHERE CURRENT OF. FOR UPDATE locks the selected rows against conflicting updates by other transactions;
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    CURSOR curve_cursor IS
        SELECT student_id, score, grade
        FROM ENROLLMENTS
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score ENROLLMENTS.score%TYPE;
    v_new_grade ENROLLMENTS.grade%TYPE;
    v_count NUMBER := 0;

BEGIN
    FOR rec IN curve_cursor LOOP

        v_new_score := LEAST(rec.score + 3, 100);

        v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

        UPDATE ENROLLMENTS
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF curve_cursor;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id || ': ' ||
            TO_CHAR(rec.score, 'FM990.0') ||
            ' (' || rec.grade || ') -> ' ||
            TO_CHAR(v_new_score, 'FM990.0') ||
            ' (' || v_new_grade || ')'
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

END;
/

-- ===========================================
-- TASK G1: This PL/SQL block generates a Computer Science course performance report using an explicit outer cursor and a parameterized inner cursor, 
-- calculates enrollment and score statistics inside loops, identifies students below each course average, and summarizes the best-performing course.
-- Student: [SHEMA CEDRIC] | ID: [29545], [MUTIMURA DANNY] | ID: [29643]
-- ===========================================

DECLARE
    CURSOR course_cursor IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               max_students
        FROM COURSES
        WHERE department = 'Computer Science'
        ORDER BY course_code;

    CURSOR enrollment_cursor(p_course_id COURSES.course_id%TYPE) IS
        SELECT s.student_id,
               s.first_name || ' ' || s.last_name AS full_name,
               e.score
        FROM ENROLLMENTS e
        JOIN STUDENTS s
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id;

    v_course course_cursor%ROWTYPE;

    TYPE t_id_tab IS TABLE OF STUDENTS.student_id%TYPE
        INDEX BY PLS_INTEGER;
    TYPE t_name_tab IS TABLE OF VARCHAR2(200)
        INDEX BY PLS_INTEGER;
    TYPE t_score_tab IS TABLE OF ENROLLMENTS.score%TYPE
        INDEX BY PLS_INTEGER;

    v_ids   t_id_tab;
    v_names t_name_tab;
    v_scores t_score_tab;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_min_score ENROLLMENTS.score%TYPE;
    v_max_score ENROLLMENTS.score%TYPE;
    v_average NUMBER;
    v_label VARCHAR2(30);

    v_index PLS_INTEGER;
    v_below_average NUMBER := 0;
    v_courses_processed NUMBER := 0;
    v_highest_average NUMBER := NULL;
    v_best_course VARCHAR2(200) := 'No graded courses';

BEGIN
    OPEN course_cursor;

    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

        v_enrolled := 0;
        v_graded := 0;
        v_total_score := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average := NULL;

        v_ids.DELETE;
        v_names.DELETE;
        v_scores.DELETE;

        FOR r IN enrollment_cursor(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            v_ids(v_enrolled) := r.student_id;
            v_names(v_enrolled) := r.full_name;
            v_scores(v_enrolled) := r.score;

            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + r.score;

                IF v_min_score IS NULL OR r.score < v_min_score THEN
                    v_min_score := r.score;
                END IF;

                IF v_max_score IS NULL OR r.score > v_max_score THEN
                    v_max_score := r.score;
                END IF;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := v_total_score / v_graded;

            v_label :=
                CASE
                    WHEN v_average >= 85 THEN 'Strong'
                    WHEN v_average >= 75 THEN 'Satisfactory'
                    ELSE 'Needs Attention'
                END;

            IF v_highest_average IS NULL
               OR v_average > v_highest_average THEN
                v_highest_average := v_average;
                v_best_course := v_course.course_code
                                 || ' - ' || v_course.course_name;
            END IF;
        ELSE
            v_label := 'No results yet';
        END IF;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '========================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE(
            'Enrolled: ' || v_enrolled ||
            ' / ' || NVL(TO_CHAR(v_course.max_students), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Minimum score: ' || v_min_score);
            DBMS_OUTPUT.PUT_LINE('Maximum score: ' || v_max_score);
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' || ROUND(v_average, 2)
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);
        DBMS_OUTPUT.PUT_LINE('Students below course average:');

        v_index := 1;

        WHILE v_index <= v_enrolled LOOP
            IF v_scores(v_index) IS NOT NULL
               AND v_average IS NOT NULL
               AND v_scores(v_index) < v_average THEN

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || v_names(v_index) ||
                    ' (ID: ' || v_ids(v_index) ||
                    ', Score: ' || v_scores(v_index) || ')'
                );

                v_below_average := v_below_average + 1;
            END IF;

            v_index := v_index + 1;
        END LOOP;

        IF v_graded > 0 THEN
            IF v_below_average = 0 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'No students below the course average.'
                );
            END IF;
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'No graded students to compare.'
            );
        END IF;

    END LOOP;

    CLOSE course_cursor;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== FINAL SUMMARY ==========');
    DBMS_OUTPUT.PUT_LINE(
        'Courses processed: ' || v_courses_processed
    );
    DBMS_OUTPUT.PUT_LINE(
        'Course with highest average: ' || v_best_course
    );

    IF v_highest_average IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' || ROUND(v_highest_average, 2)
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students found: ' || v_below_average
    );

END;
/