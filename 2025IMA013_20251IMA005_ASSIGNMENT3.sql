 GROUP members:isimbi ange christa 20251IMA005
                      umutoni wase sonia 20251IMA013
A1: Find students whose average graded-course score is at least 85

WITH student_scores AS (
    SELECT
        s.student_id,

    
        s.first_name || ' ' || s.last_name AS full_name,

        --
        COUNT(e.score) AS graded_courses,

        
        ROUND(AVG(e.score), 1) AS average_score,

        
        MAX(e.score) AS highest_score

    FROM students s
    JOIN enrollments e
        ON s.student_id = e.student_id


    WHERE e.score IS NOT NULL

    
    GROUP BY s.student_id, s.first_name, s.last_name
)


SELECT
    full_name,
    graded_courses,
    average_score,
    highest_score,
    RANK() OVER (ORDER BY average_score DESC) AS student_rank

FROM student_scores


WHERE average_score >= 85


ORDER BY student_rank;

Comment:This query displays students whose average score is 85 or above. It shows their full names, number of graded courses, average score, highest score, and rank.

A2: Course enrolment and fill rate report.

SET SERVEROUTPUT ON;

DECLARE
    v_course_id   courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_credits     courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled    NUMBER;
    v_fill_rate   NUMBER;
    v_label       VARCHAR2(30);

    v_low_count      NUMBER := 0;
    v_moderate_count NUMBER := 0;
    v_high_count     NUMBER := 0;

BEGIN

    FOR v_course_id IN 101..115 LOOP


        SELECT c.course_code,
               c.credits,
               c.max_students,
               (SELECT COUNT(*)
                FROM enrollments e
                WHERE e.course_id = c.course_id)
        INTO v_course_code,
             v_credits,
             v_max_students,
             v_enrolled
        FROM courses c
        WHERE c.course_id = v_course_id;

        v_fill_rate := ROUND(
            v_enrolled / v_max_students * 100, 1
        );


        v_label := CASE
            WHEN v_fill_rate < 20 THEN 'Low Demand'
            WHEN v_fill_rate < 50 THEN 'Moderate Demand'
            ELSE 'High Demand'
        END;

        -- Count courses in each category
        IF v_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_label = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || v_fill_rate || '%' ||
            ' | ' || v_label
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);

END;
/
Comment: This program displays course details, calculates the fill rate, classifies courses by demand, and counts each demand category.

B1: Update graded enrollments in Mathematics courses.

SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE grade IS NOT NULL
    AND course_id IN (
        SELECT course_id
        FROM courses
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
Comment: This program updates graded enrollments in Mathematics courses, displays the number of updated rows, and rolls back the changes.

 B2: Delete an enrollment and check if it was found.

SET SERVEROUTPUT ON;

DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
    DELETE FROM enrollments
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
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 105;
BEGIN
    DELETE FROM enrollments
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
Comment:SQL%ISOPEN always returns FALSE because Oracle automatically closes implicit cursors after executing SQL statements.
-C1: Display students in the 2024-09-01 cohort.

SET SERVEROUTPUT ON;

DECLARE
    CURSOR student_cursor IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM students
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
            v_count || '. ' || v_student.full_name ||
            ' (' || v_student.student_id || ') | ' ||
            v_student.email || ' | GPA ' ||
            TO_CHAR(v_student.gpa, 'FM990.0')
        );
    END LOOP;

    CLOSE student_cursor;

    IF v_count > 0 THEN
        v_average_gpa := v_total_gpa / v_count;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
    DBMS_OUTPUT.PUT_LINE(
        'Average GPA: ' || TO_CHAR(v_average_gpa, 'FM990.0')
    );
END;
/
Comment: This program uses a cursor to get students enrolled on 2024-09-01, displays their details in GPA order, and calculates the total students and average GPA.
-- C2: Display the top 5 highest-paid employees using cursor attributes.

SET SERVEROUTPUT ON;

DECLARE
    CURSOR emp_cursor IS
        SELECT first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC;

    v_emp emp_cursor%ROWTYPE;

BEGIN
    IF emp_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed');
    END IF;

    OPEN emp_cursor;

    IF emp_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed');
    END IF;

    LOOP
        FETCH emp_cursor INTO v_emp;
        EXIT WHEN emp_cursor%NOTFOUND OR emp_cursor%ROWCOUNT > 5;

        DBMS_OUTPUT.PUT_LINE(
            emp_cursor%ROWCOUNT || '. ' ||
            v_emp.first_name || ' ' || v_emp.last_name ||
            ' | Salary: ' || v_emp.salary
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Rows fetched: ' || emp_cursor%ROWCOUNT);

    CLOSE emp_cursor;

    IF emp_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed');
    END IF;
END;
/


Comment: This program displays the top five highest-paid employees, checks the cursor state, and shows how many rows were fetched.

 D1: Display course rosters and summarize student scores.

SET SERVEROUTPUT ON;

DECLARE
    CURSOR roster_cursor(p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM students s
        JOIN enrollments e ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_course_name courses.course_name%TYPE;
    v_count NUMBER;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;

BEGIN
    FOR c IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        DBMS_OUTPUT.PUT_LINE('Course: ' || c.course_name);

        v_count := 0;
        v_graded := 0;
        v_total_score := 0;

        FOR r IN roster_cursor(c.course_id) LOOP
            v_count := v_count + 1;

            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + r.score;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                r.full_name || ' | ' ||
                CASE
                    WHEN r.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(r.score)
                END ||
                ' | ' || NVL(r.grade, 'Not graded')
            );
        END LOOP;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
            DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

            IF v_graded > 0 THEN
                v_average := v_total_score / v_graded;
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    ROUND(v_average, 2)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: N/A');
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------');

    END LOOP;
END;
/
Comment: This program displays student rosters for selected courses and calculates the total students, graded students, and average score for each course.

D2:Staff Above Their Department Average.

SET SERVEROUTPUT ON;

DECLARE
    CURSOR employee_cursor(p_department VARCHAR2, p_min_salary NUMBER) IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE TRIM(department) = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_average_salary NUMBER;
    v_staff_count NUMBER;
    v_total_listed NUMBER := 0;

BEGIN
    FOR d IN (
        SELECT department_name
        FROM departments
        ORDER BY department_id
    ) LOOP

        SELECT AVG(salary), COUNT(*)
        INTO v_average_salary, v_staff_count
        FROM employees
        WHERE TRIM(department) = d.department_name;

        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            FOR e IN employee_cursor(d.department_name, v_average_salary) LOOP
                v_total_listed := v_total_listed + 1;

                DBMS_OUTPUT.PUT_LINE(
                    e.first_name || ' ' || e.last_name ||
                    ' | Salary: ' || e.salary ||
                    ' | Above average by: ' ||
                    ROUND(e.salary - v_average_salary, 2)
                );
            END LOOP;
        END IF;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total_listed);
END;
/
Comment: This program displays employees earning above their department's average salary and calculates how much they earn above the average.

 E1: One Cursor, Three Reports

SET SERVEROUTPUT ON;

DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';

    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(100);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;

    v_count NUMBER := 0;
    v_valid BOOLEAN := TRUE;

BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name,
                   gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name,
                   gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name,
                   gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
        v_valid := FALSE;
    END IF;

    IF v_valid THEN
        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);

        LOOP
            FETCH v_cursor INTO
                v_student_id, v_full_name, v_gpa, v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' ||
                v_full_name || ' | GPA: ' ||
                v_gpa || ' | Enrolled: ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);

        CLOSE v_cursor;
    END IF;
END;
/
Comment: This program uses one cursor to display honours, probation, or new intake students and counts the rows returned for each report.

 F1: Score Curve for Introduction to Programming

SET SERVEROUTPUT ON;

DECLARE
    CURSOR score_cursor IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score NUMBER;
    v_new_grade VARCHAR2(2);
    v_count NUMBER := 0;

BEGIN
    FOR s IN score_cursor LOOP
        v_new_score := LEAST(s.score + 3, 100);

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
        WHERE CURRENT OF score_cursor;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || s.student_id || ': ' ||
            s.score || ' (' || s.grade || ') -> ' ||
            v_new_score || ' (' || v_new_grade || ')'
        );

        v_count := v_count + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_count);

    ROLLBACK;
END;
/
Comment: This program adds 3 points to graded scores below 80, updates their letter grades, displays the changes, and rolls back the updates.
FOR UPDATE locks the selected rows to prevent other transactions from changing them during processing. The locks are released when the transaction commits or rolls back.

G1: Computer Science Course Performance Report

SET SERVEROUTPUT ON;

DECLARE
    CURSOR course_cursor IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;

    CURSOR enrollment_cursor(p_course_id NUMBER) IS
        SELECT e.student_id, e.score, s.first_name, s.last_name
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.student_id;

    v_course course_cursor%ROWTYPE;
    v_enrolled NUMBER;
    v_graded NUMBER;
    v_below_average NUMBER;
    v_total_below NUMBER := 0;
    v_course_count NUMBER := 0;

    v_score NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_average NUMBER;
    v_sum NUMBER;

    v_label VARCHAR2(30);
    v_highest_average NUMBER := -1;
    v_highest_course VARCHAR2(100) := 'None';

BEGIN
    OPEN course_cursor;

    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;

        v_course_count := v_course_count + 1;
        v_enrolled := 0;
        v_graded := 0;
        v_below_average := 0;
        v_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average := NULL;

        FOR e IN enrollment_cursor(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum := v_sum + e.score;

                IF v_min_score IS NULL OR e.score < v_min_score THEN
                    v_min_score := e.score;
                END IF;

                IF v_max_score IS NULL OR e.score > v_max_score THEN
                    v_max_score := e.score;
                END IF;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := v_sum / v_graded;
        END IF;

        CASE
            WHEN v_graded = 0 THEN
                v_label := 'No results yet';
            WHEN v_average >= 85 THEN
                v_label := 'Strong';
            WHEN v_average >= 75 THEN
                v_label := 'Satisfactory';
            ELSE
                v_label := 'Needs Attention';
        END CASE;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Minimum score: ' || NVL(TO_CHAR(v_min_score), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Maximum score: ' || NVL(TO_CHAR(v_max_score), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Average score: ' || NVL(TO_CHAR(ROUND(v_average, 2)), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);

        IF v_graded > 0 THEN
            FOR e IN enrollment_cursor(v_course.course_id) LOOP
                IF e.score IS NOT NULL AND e.score < v_average THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'Below average: ' || e.first_name || ' ' ||
                        e.last_name || ' (' || e.score || ')'
                    );
                    v_below_average := v_below_average + 1;
                END IF;
            END LOOP;
        END IF;

        v_total_below := v_total_below + v_below_average;

        IF v_average IS NOT NULL AND v_average > v_highest_average THEN
            v_highest_average := v_average;
            v_highest_course := v_course.course_code || ' - ' || v_course.course_name;
        END IF;
    END LOOP;

    CLOSE course_cursor;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('SUMMARY');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_course_count);
    DBMS_OUTPUT.PUT_LINE('Course with highest average: ' || v_highest_course);

    IF v_highest_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE('Highest average score: ' || ROUND(v_highest_average, 2));
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total below-average students found: ' || v_total_below);

END;
/
Comment: This program generates a performance report for Computer Science courses, calculates scores and averages, identifies below-average students, and summarizes the results.
