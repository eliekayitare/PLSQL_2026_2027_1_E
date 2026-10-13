-- Task A1: Student Performance Query
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_enrollment_count,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS student_rank
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
HAVING AVG(e.score) >= 85
ORDER BY student_rank, full_name;

-- Task A2: Course Fill-Rate Analysis
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    v_course_id      COURSES.COURSE_ID%TYPE;
    v_course_code    COURSES.COURSE_CODE%TYPE;
    v_credits        COURSES.CREDITS%TYPE;
    v_max_students   COURSES.MAX_STUDENTS%TYPE;
    v_enrolled       NUMBER;
    v_fill_rate      NUMBER;
    v_demand         VARCHAR2(20);

    v_low_count      NUMBER := 0;
    v_moderate_count NUMBER := 0;
    v_high_count     NUMBER := 0;
BEGIN
    FOR i IN 101..115 LOOP
        SELECT course_id, course_code, credits, max_students
        INTO v_course_id, v_course_code, v_credits, v_max_students
        FROM courses
        WHERE course_id = i;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = i;

        IF v_max_students > 0 THEN
            v_fill_rate := (v_enrolled / v_max_students) * 100;
        ELSE
            v_fill_rate := 0;
        END IF;

        CASE
            WHEN v_fill_rate < 20 THEN
                v_demand := 'Low Demand';
                v_low_count := v_low_count + 1;
            WHEN v_fill_rate < 50 THEN
                v_demand := 'Moderate Demand';
                v_moderate_count := v_moderate_count + 1;
            ELSE
                v_demand := 'High Demand';
                v_high_count := v_high_count + 1;
        END CASE;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || ROUND(v_fill_rate, 2) || '%' ||
            ' | Demand: ' || v_demand
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
END;
/
-- Task B1: Update Mathematics Enrollment Status
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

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
        DBMS_OUTPUT.PUT_LINE('At least one enrollment was updated.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments were updated.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Rows updated: ' || SQL%ROWCOUNT
    );

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'Changes rolled back; no updates from this block were kept.'
    );
END;
/
-- Task B2: Enrollment Deletion Checks
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    v_student_id NUMBER := 1050;
    v_course_id  NUMBER := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No matching enrollment found.');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Enrollment deleted. Rows affected: ' || SQL%ROWCOUNT
        );
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/

DECLARE
    v_student_id NUMBER := 1050;
    v_course_id  NUMBER := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No matching enrollment found.');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Enrollment deleted. Rows affected: ' || SQL%ROWCOUNT
        );
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/

-- SQL%ISOPEN is always FALSE for an implicit cursor
-- because Oracle closes it automatically after the statement.

-- Task C1: Student Cohort Cursor
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_students IS
        SELECT student_id,
               first_name,
               last_name,
               email,
               gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_student c_students%ROWTYPE;
    v_count   NUMBER := 0;
    v_gpa_sum NUMBER := 0;
    v_gpa_count NUMBER := 0;
BEGIN
    OPEN c_students;

    LOOP
        FETCH c_students INTO v_student;
        EXIT WHEN c_students%NOTFOUND;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ID: ' || v_student.student_id ||
            ' | Name: ' || v_student.first_name || ' ' ||
            v_student.last_name ||
            ' | Email: ' || v_student.email ||
            ' | GPA: ' || NVL(TO_CHAR(v_student.gpa), 'N/A')
        );

        IF v_student.gpa IS NOT NULL THEN
            v_gpa_sum := v_gpa_sum + v_student.gpa;
            v_gpa_count := v_gpa_count + 1;
        END IF;
    END LOOP;

    CLOSE c_students;

    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);

    IF v_gpa_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Average GPA: ' || ROUND(v_gpa_sum / v_gpa_count, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average GPA: N/A');
    END IF;
END;
/
-- Task C2: Top Five Highest-Paid Employees
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_employees IS
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        ORDER BY salary DESC;

    v_employee c_employees%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Cursor open before OPEN: ' ||
        CASE WHEN c_employees%ISOPEN THEN 'YES' ELSE 'NO' END
    );

    OPEN c_employees;

    DBMS_OUTPUT.PUT_LINE(
        'Cursor open after OPEN: ' ||
        CASE WHEN c_employees%ISOPEN THEN 'YES' ELSE 'NO' END
    );

    LOOP
        FETCH c_employees INTO v_employee;
        EXIT WHEN c_employees%NOTFOUND OR c_employees%ROWCOUNT > 5;

        DBMS_OUTPUT.PUT_LINE(
            c_employees%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name ||
            ' | Employee ID: ' || v_employee.employee_id ||
            ' | Salary: ' || v_employee.salary
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || LEAST(c_employees%ROWCOUNT, 5)
    );

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE(
        'Cursor open after CLOSE: ' ||
        CASE WHEN c_employees%ISOPEN THEN 'YES' ELSE 'NO' END
    );
END;
/
-- Task D1: Parameterized Course Roster
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_roster(p_course_id COURSES.COURSE_ID%TYPE) IS
        SELECT s.first_name,
               s.last_name,
               e.score,
               e.grade
        FROM enrollments e
        JOIN students s
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_course_name COURSES.COURSE_NAME%TYPE;
    v_student_count NUMBER;
    v_graded_count NUMBER;
    v_score_sum NUMBER;
    v_average_score NUMBER;
    v_found BOOLEAN;

BEGIN
    FOR c IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        DBMS_OUTPUT.PUT_LINE('Course: ' || c.course_name);

        v_student_count := 0;
        v_graded_count := 0;
        v_score_sum := 0;
        v_found := FALSE;

        FOR r IN c_roster(c.course_id) LOOP
            v_found := TRUE;
            v_student_count := v_student_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                r.first_name || ' ' || r.last_name ||
                ' | Score: ' || NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' || NVL(r.grade, 'N/A')
            );

            IF r.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_sum := v_score_sum + r.score;
            END IF;
        END LOOP;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Total students: ' || v_student_count
            );
            DBMS_OUTPUT.PUT_LINE(
                'Graded students: ' || v_graded_count
            );

            IF v_graded_count > 0 THEN
                v_average_score := v_score_sum / v_graded_count;
                DBMS_OUTPUT.PUT_LINE(
                    'Average score: ' || ROUND(v_average_score, 2)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average score: N/A');
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE('--------------------');
    END LOOP;
END;
/
-- Task D2: Department Salary Analysis
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_departments IS
        SELECT department_name
        FROM departments
        ORDER BY department_name;

    CURSOR c_staff(
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_department departments.department_name%TYPE;
    v_average_salary NUMBER;
    v_employee_count NUMBER;
    v_total_listed NUMBER := 0;
BEGIN
    FOR d IN c_departments LOOP
        SELECT AVG(salary)
        INTO v_average_salary
        FROM employees
        WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || d.department_name
        );

        v_employee_count := 0;

        IF v_average_salary IS NOT NULL THEN
            FOR e IN c_staff(d.department_name, v_average_salary) LOOP
                v_employee_count := v_employee_count + 1;
                v_total_listed := v_total_listed + 1;

                DBMS_OUTPUT.PUT_LINE(
                    'Employee: ' || e.first_name || ' ' || e.last_name ||
                    ' | ID: ' || e.employee_id ||
                    ' | Salary: ' || e.salary ||
                    ' | Above Average: ' ||
                    ROUND(e.salary - v_average_salary, 2)
                );
            END LOOP;
        END IF;

        IF v_employee_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'No employees earn above the department average.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('--------------------');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed: ' || v_total_listed
    );
END;
/
-- Task E1: Student Reports Using SYS_REFCURSOR
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    v_report VARCHAR2(30);
    v_report_cursor SYS_REFCURSOR;

    v_student_id STUDENTS.STUDENT_ID%TYPE;
    v_full_name VARCHAR2(200);
    v_gpa STUDENTS.GPA%TYPE;
    v_enrollment_date STUDENTS.ENROLLMENT_DATE%TYPE;

    v_count NUMBER;
BEGIN
    FOR i IN 1..4 LOOP
        IF i = 1 THEN
            v_report := 'HONOURS';
        ELSIF i = 2 THEN
            v_report := 'PROBATION';
        ELSIF i = 3 THEN
            v_report := 'NEW_INTAKE';
        ELSE
            v_report := 'UNKNOWN';
        END IF;

        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
        v_count := 0;

        IF v_report = 'HONOURS' THEN
            OPEN v_report_cursor FOR
                SELECT student_id,
                       first_name || ' ' || last_name,
                       gpa,
                       enrollment_date
                FROM students
                WHERE gpa >= 3.7
                ORDER BY gpa DESC;

        ELSIF v_report = 'PROBATION' THEN
            OPEN v_report_cursor FOR
                SELECT student_id,
                       first_name || ' ' || last_name,
                       gpa,
                       enrollment_date
                FROM students
                WHERE gpa < 3.0
                ORDER BY gpa ASC;

        ELSIF v_report = 'NEW_INTAKE' THEN
            OPEN v_report_cursor FOR
                SELECT student_id,
                       first_name || ' ' || last_name,
                       gpa,
                       enrollment_date
                FROM students
                WHERE enrollment_date >= DATE '2024-09-01'
                ORDER BY enrollment_date DESC;

        ELSE
            DBMS_OUTPUT.PUT_LINE('Unknown report type.');
        END IF;

        IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
            LOOP
                FETCH v_report_cursor
                INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;

                EXIT WHEN v_report_cursor%NOTFOUND;

                v_count := v_count + 1;

                DBMS_OUTPUT.PUT_LINE(
                    v_student_id || ' | ' || v_full_name ||
                    ' | GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A') ||
                    ' | Enrollment Date: ' ||
                    TO_CHAR(v_enrollment_date, 'YYYY-MM-DD')
                );
            END LOOP;

            CLOSE v_report_cursor;
            DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_count);
        END IF;

        DBMS_OUTPUT.PUT_LINE('--------------------');
    END LOOP;
END;
/
-- Task F1: Update Scores Using a Cursor
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_enrollments IS
        SELECT student_id, course_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_count NUMBER := 0;
    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
BEGIN
    FOR r IN c_enrollments LOOP
        v_new_score := LEAST(r.score + 3, 100);

        v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

        DBMS_OUTPUT.PUT_LINE(
            'Student ID: ' || r.student_id ||
            ' | Before: ' || r.score ||
            ' (' || NVL(r.grade, 'N/A') || ')' ||
            ' | After: ' || v_new_score ||
            ' (' || v_new_grade || ')'
        );

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_enrollments;

        v_count := v_count + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total rows updated: ' || v_count);

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/

-- FOR UPDATE locks selected rows while the cursor is active.
-- ROLLBACK undoes the changes and releases transaction locks.

-- Task G1: Computer Science Course Performance Report
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- Student: Umwali Keza Kenia
-- Student ID: 29079

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;

    CURSOR c_enrollments(p_course_id courses.course_id%TYPE) IS
        SELECT e.student_id, e.score
        FROM enrollments e
        WHERE e.course_id = p_course_id;

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_max_students courses.max_students%TYPE;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_score_sum NUMBER;
    v_average NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_below_average NUMBER;
    v_course_label VARCHAR2(30);

    v_courses_processed NUMBER := 0;
    v_total_below_average NUMBER := 0;
    v_highest_average NUMBER := -1;
    v_highest_course VARCHAR2(100) := 'N/A';
BEGIN
    OPEN c_courses;

    LOOP
        FETCH c_courses
        INTO v_course_id, v_course_code, v_course_name,
             v_instructor, v_max_students;

        EXIT WHEN c_courses%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;
        v_enrolled := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_below_average := 0;

        FOR r IN c_enrollments(v_course_id) LOOP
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
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code ||
                             ' - ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled ||
                             ' / ' || v_max_students);
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);

        IF v_graded = 0 THEN
            v_course_label := 'No results yet';
            DBMS_OUTPUT.PUT_LINE('No graded scores available.');
        ELSE
            v_average := v_score_sum / v_graded;

            IF v_average >= 85 THEN
                v_course_label := 'Strong';
            ELSIF v_average >= 75 THEN
                v_course_label := 'Satisfactory';
            ELSE
                v_course_label := 'Needs Attention';
            END IF;

            FOR r IN c_enrollments(v_course_id) LOOP
                IF r.score IS NOT NULL AND r.score < v_average THEN
                    v_below_average := v_below_average + 1;
                    DBMS_OUTPUT.PUT_LINE(
                        'Below-average student ID: ' || r.student_id ||
                        ' | Score: ' || r.score
                    );
                END IF;
            END LOOP;

            v_total_below_average :=
                v_total_below_average + v_below_average;

            IF v_average > v_highest_average THEN
                v_highest_average := v_average;
                v_highest_course := v_course_code;
            END IF;

            DBMS_OUTPUT.PUT_LINE('Minimum score: ' || v_min_score);
            DBMS_OUTPUT.PUT_LINE('Maximum score: ' || v_max_score);
            DBMS_OUTPUT.PUT_LINE('Average score: ' || ROUND(v_average, 2));
            DBMS_OUTPUT.PUT_LINE('Below-average students: ' ||
                                 v_below_average);
        END IF;

        DBMS_OUTPUT.PUT_LINE('Performance: ' || v_course_label);
        DBMS_OUTPUT.PUT_LINE('-----------------------------');
    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('===== SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);
    DBMS_OUTPUT.PUT_LINE('Highest-average course: ' || v_highest_course);

    IF v_highest_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average: ' || ROUND(v_highest_average, 2)
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students counted: ' ||
        v_total_below_average
    );
END;
/