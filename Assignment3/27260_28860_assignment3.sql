--A1

SET SERVEROUTPUT ON;
SELECT
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank;
```





--A2

DECLARE
    v_course_code COURSES.COURSE_CODE%TYPE;
    v_credits COURSES.CREDITS%TYPE;
    v_max_students COURSES.MAX_STUDENTS%TYPE;
    v_enrolled NUMBER;
    v_fill_rate NUMBER;
    v_demand VARCHAR2(20);

    v_low NUMBER := 0;
    v_moderate NUMBER := 0;
    v_high NUMBER := 0;
BEGIN
    FOR i IN 101..115 LOOP
        SELECT course_code, credits, max_students
        INTO v_course_code, v_credits, v_max_students
        FROM courses
        WHERE course_id = i;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = i;

        v_fill_rate := (v_enrolled / v_max_students) * 100;

        IF v_fill_rate < 20 THEN
            v_demand := 'Low Demand';
            v_low := v_low + 1;
        ELSIF v_fill_rate < 50 THEN
            v_demand := 'Moderate';
            v_moderate := v_moderate + 1;
        ELSE
            v_demand := 'High Demand';
            v_high := v_high + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_course_code || ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || ROUND(v_fill_rate, 1) || '%' ||
            ' | ' || v_demand
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high);
END;
/





--B1

BEGIN
    UPDATE enrollments e
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    DBMS_OUTPUT.PUT_LINE('Rows updated: ' || SQL%ROWCOUNT);

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/





--B2

BEGIN
    DELETE FROM enrollments
    WHERE student_id = 1050
      AND course_id = 999;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Rows deleted: ' || SQL%ROWCOUNT);

    ROLLBACK;
END;
/

BEGIN
    DELETE FROM enrollments
    WHERE student_id = 1050
      AND course_id = 105;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Rows deleted: ' || SQL%ROWCOUNT);

    ROLLBACK;
END;
/





--C1

DECLARE
    CURSOR c_students IS
        SELECT *
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_student students%ROWTYPE;
    v_count NUMBER := 0;
    v_total_gpa NUMBER := 0;
BEGIN
    OPEN c_students;

    LOOP
        FETCH c_students INTO v_student;
        EXIT WHEN c_students%NOTFOUND;

        v_count := v_count + 1;
        v_total_gpa := v_total_gpa + v_student.gpa;

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ' || v_student.first_name || ' ' ||
            v_student.last_name || ' | GPA: ' || v_student.gpa
        );
    END LOOP;

    CLOSE c_students;

    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_count);

    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Average GPA: ' || ROUND(v_total_gpa / v_count, 2)
        );
    END IF;
END;
/





--C2

DECLARE
    CURSOR c_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC;

    v_employee c_employees%ROWTYPE;
BEGIN
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed.');
    END IF;

    OPEN c_employees;

    DBMS_OUTPUT.PUT_LINE('Cursor open: ' || 
        CASE WHEN c_employees%ISOPEN THEN 'YES' ELSE 'NO' END);

    LOOP
        FETCH c_employees INTO v_employee;
        EXIT WHEN c_employees%NOTFOUND OR c_employees%ROWCOUNT > 5;

        DBMS_OUTPUT.PUT_LINE(
            c_employees%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name || ' | Salary: ' ||
            v_employee.salary
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Rows fetched: ' || c_employees%ROWCOUNT);

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE('Cursor open after close: ' ||
        CASE WHEN c_employees%ISOPEN THEN 'YES' ELSE 'NO' END);
END;
/






--D1

DECLARE
    CURSOR c_roster(p_course_id NUMBER) IS
        SELECT s.first_name, s.last_name, e.score, e.grade
        FROM students s
        JOIN enrollments e ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_students NUMBER;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_course_name courses.course_name%TYPE;
BEGIN
    FOR c IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('Course: ' || c.course_name);

        v_students := 0;
        v_graded := 0;
        v_total_score := 0;

        FOR r IN c_roster(c.course_id) LOOP
            v_students := v_students + 1;

            DBMS_OUTPUT.PUT_LINE(
                r.first_name || ' ' || r.last_name ||
                ' | Score: ' || NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' || NVL(r.grade, 'N/A')
            );

            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + r.score;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total students: ' || v_students);
        DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' || ROUND(v_total_score / v_graded, 2)
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('Average score: No graded students');
        END IF;

        IF v_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------');
    END LOOP;
END;
/





--D2

DECLARE
    CURSOR c_departments IS
        SELECT department_id, department_name
        FROM departments
        ORDER BY department_id;

    CURSOR c_employees(p_department VARCHAR2, p_min_salary NUMBER) IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary NUMBER;
    v_count NUMBER := 0;
    v_dept_count NUMBER;
BEGIN
    FOR d IN c_departments LOOP
        SELECT AVG(salary), COUNT(*)
        INTO v_avg_salary, v_dept_count
        FROM employees
        WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);
        DBMS_OUTPUT.PUT_LINE('Average Salary: ' || NVL(TO_CHAR(ROUND(v_avg_salary, 2)), 'No staff'));

        IF v_dept_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department.');
        ELSE
            FOR e IN c_employees(d.department_name, v_avg_salary) LOOP
                DBMS_OUTPUT.PUT_LINE(
                    e.first_name || ' ' || e.last_name ||
                    ' | Salary: ' || e.salary ||
                    ' | Above Average: ' || ROUND(e.salary - v_avg_salary, 2)
                );
                v_count := v_count + 1;
            END LOOP;
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_count);
END;
/





--E1

DECLARE
    v_report VARCHAR2(20) := 'HONOURS';
    v_student_id STUDENTS.STUDENT_ID%TYPE;
    v_first_name STUDENTS.FIRST_NAME%TYPE;
    v_last_name STUDENTS.LAST_NAME%TYPE;
    v_gpa STUDENTS.GPA%TYPE;
    v_status STUDENTS.STATUS%TYPE;
    v_count NUMBER := 0;
    v_report_cursor SYS_REFCURSOR;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_report_cursor FOR
            SELECT student_id, first_name, last_name, gpa, status
            FROM students
            WHERE gpa >= 3.5;

    ELSIF v_report = 'PROBATION' THEN
        OPEN v_report_cursor FOR
            SELECT student_id, first_name, last_name, gpa, status
            FROM students
            WHERE gpa < 2.0;

    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_report_cursor FOR
            SELECT student_id, first_name, last_name, gpa, status
            FROM students
            WHERE enrollment_date = DATE '2024-09-01';

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type.');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        LOOP
            FETCH v_report_cursor
            INTO v_student_id, v_first_name, v_last_name, v_gpa, v_status;

            EXIT WHEN v_report_cursor%NOTFOUND;

            v_count := v_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' || v_first_name || ' ' ||
                v_last_name || ' | GPA: ' || v_gpa ||
                ' | Status: ' || v_status
            );
        END LOOP;

        CLOSE v_report_cursor;
        DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
    END IF;
END;
/





--F1

DECLARE
    CURSOR c_enrollments IS
        SELECT enrollment_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_count NUMBER := 0;
    v_new_score NUMBER;
BEGIN
    FOR r IN c_enrollments LOOP
        v_new_score := LEAST(r.score + 3, 100);

        UPDATE enrollments
        SET score = v_new_score,
            grade = CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END
        WHERE CURRENT OF c_enrollments;

        v_count := v_count + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Rows updated: ' || v_count);

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/






--G1

DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;

    CURSOR c_enrollments(p_course_id NUMBER) IS
        SELECT s.first_name, s.last_name, e.score
        FROM enrollments e
        JOIN students s ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id;

    v_count NUMBER;
    v_graded NUMBER;
    v_total NUMBER;
    v_min NUMBER;
    v_max NUMBER;
    v_avg NUMBER;
    v_below NUMBER;
    v_course_count NUMBER := 0;
    v_total_below NUMBER := 0;
    v_highest_avg NUMBER := -1;
    v_highest_course VARCHAR2(20) := 'None';
BEGIN
    FOR c IN c_courses LOOP
        v_count := 0;
        v_graded := 0;
        v_total := 0;
        v_min := NULL;
        v_max := NULL;
        v_below := 0;

        FOR e IN c_enrollments(c.course_id) LOOP
            v_count := v_count + 1;

            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total := v_total + e.score;

                IF v_min IS NULL OR e.score < v_min THEN
                    v_min := e.score;
                END IF;

                IF v_max IS NULL OR e.score > v_max THEN
                    v_max := e.score;
                END IF;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Course: ' || c.course_code || ' - ' || c.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || c.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_count);
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);

        IF v_graded > 0 THEN
            v_avg := v_total / v_graded;

            DBMS_OUTPUT.PUT_LINE('Minimum Score: ' || v_min);
            DBMS_OUTPUT.PUT_LINE('Maximum Score: ' || v_max);
            DBMS_OUTPUT.PUT_LINE('Average Score: ' || ROUND(v_avg, 2));

            IF v_avg >= 85 THEN
                DBMS_OUTPUT.PUT_LINE('Label: Strong');
            ELSIF v_avg >= 75 THEN
                DBMS_OUTPUT.PUT_LINE('Label: Satisfactory');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Label: Needs Attention');
            END IF;

            IF v_avg > v_highest_avg THEN
                v_highest_avg := v_avg;
                v_highest_course := c.course_code;
            END IF;

            FOR e IN c_enrollments(c.course_id) LOOP
                IF e.score IS NOT NULL AND e.score < v_avg THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'Below Average: ' || e.first_name || ' ' || e.last_name
                    );
                    v_below := v_below + 1;
                END IF;
            END LOOP;
        ELSE
            DBMS_OUTPUT.PUT_LINE('No results yet');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Below-average students: ' || v_below);

        v_total_below := v_total_below + v_below;
        v_course_count := v_course_count + 1;

        DBMS_OUTPUT.PUT_LINE('-----------------------------');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total Courses: ' || v_course_count);
    DBMS_OUTPUT.PUT_LINE('Highest Average Course: ' || v_highest_course);
    DBMS_OUTPUT.PUT_LINE('Total Below-Average Students: ' || v_total_below);
END;
/




